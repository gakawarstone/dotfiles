#!/usr/bin/env python3
"""Local shipment list and direct carrier tracking for Quickshell."""

import fcntl
import json
import os
import re
import sys
import tempfile
import time
from datetime import datetime, timezone
from html import unescape
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote, urlencode
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import uuid4


CARRIERS = {
    "dhl": ("DHL Paket", "https://www.dhl.de/de/privatkunden/pakete-empfangen/verfolgen.html?piececode={}"),
    "hermes": ("Hermes", "https://www.myhermes.de/empfangen/sendungsverfolgung/sendungsinformation/#{}"),
    "dpd": ("DPD", "https://www.dpd.com/de/de/empfangen/sendungsverfolgung-und-live-tracking/"),
    "gls": ("GLS", "https://www.gls-pakete.de/reach-sendungsverfolgung"),
    "post": ("Deutsche Post", "https://www.deutschepost.de/de/s/sendungsverfolgung.html"),
    "express": ("DHL Express", "https://mydhl.express.dhl/de/de/tracking.html#/results?id={}"),
    "ups": ("UPS", "https://www.ups.com/track?loc=de_DE&tracknum={}"),
    "fedex": ("FedEx", "https://www.fedex.com/de-de/tracking.html"),
}
LEGACY_CARRIERS = {
    7041: "dhl", 101266: "dhl", 100031: "hermes", 100018: "hermes", 100007: "dpd",
    101070: "gls", 7044: "post", 100001: "express", 100002: "ups", 100003: "fedex",
}
DHL_SERVICES = {"dhl": "parcel-de", "express": "express", "post": "post-de"}
DHL_MIN_REQUEST_INTERVAL = 5
# DHL's public tracking endpoint can reject urllib's default client headers.
DHL_PUBLIC_HEADERS = {"User-Agent": "ParcelTracker/1.0", "Accept-Language": "de-DE,de;q=0.9"}
DHL_STATUS = {
    "pre-transit": "InfoReceived", "transit": "InTransit", "delivered": "Delivered",
    "failure": "Exception", "out-for-delivery": "OutForDelivery",
    "ready-for-pickup": "AvailableForPickup",
}
HERMES_STATUS = {
    "ANNOUNCED": "InfoReceived", "IN_TRANSIT": "InTransit", "OUT_FOR_DELIVERY": "OutForDelivery",
    "AVAILABLE_FOR_PICKUP": "AvailableForPickup", "DELIVERED": "Delivered",
    "RETURN_DELIVERED_TO_SENDER": "Returned", "RETOURE_DELIVERED": "Returned",
}
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "quickshell/parcels"


class TrackingError(Exception):
    pass


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        # Never forward a credential or tracking request to another host.
        return None


def get_json(url, headers=None):
    request = Request(url, headers={"Accept": "application/json", **(headers or {})})
    with build_opener(NoRedirect()).open(request, timeout=8) as response:
        return json.load(response)


def plain(value):
    return " ".join(unescape(re.sub(r"<[^>]*>", " ", value or "")).split())


def event_time_key(value):
    try:
        return datetime.fromisoformat(value).timestamp()
    except (ValueError, OSError, OverflowError):
        return float("-inf")


def events_from(rows):
    entries = {(row["time"], row["description"], row["location"]) for row in rows if row["description"]}
    return [
        {"time": timestamp, "description": description, "location": location}
        for timestamp, description, location in sorted(
            entries, key=lambda event: (event_time_key(event[0]), event), reverse=True
        )
    ]


def hermes_tracking(parcel):
    url = "https://api.my-deliveries.de/tnt/v2/shipments/search/" + quote(parcel["number"], safe="")
    shipments = get_json(url, {"X-Language": "de"})
    if not isinstance(shipments, list):
        raise TrackingError("Не удалось разобрать ответ Hermes")
    if not shipments:
        return None
    progress = shipments[0].get("parcelProgress") or []
    if not progress:
        return None

    # The public tracking page uses the most recent progress event as its headline.
    current = max(progress, key=lambda row: event_time_key(row.get("timestamp") or ""))
    status = HERMES_STATUS.get(current.get("parcelStatus"), "Update")
    if status == "Update" and current.get("status") == "UNHAPPY":
        status = "Exception"
    events = events_from({
        "time": row.get("timestamp") or "",
        "description": plain(row.get("historyText") or row.get("headlineText")),
        "location": "",
    } for row in progress)
    return status, events


def dhl_tracking(parcel, key):
    params = {
        "trackingNumber": parcel["number"], "service": DHL_SERVICES[parcel["carrier"]], "language": "de",
    }
    if parcel.get("postcode"):
        params["recipientPostalCode"] = parcel["postcode"]
    data = get_json("https://api-eu.dhl.com/track/shipments?" + urlencode(params), {"DHL-API-Key": key})
    if not isinstance(data, dict) or "shipments" not in data:
        raise TrackingError("Не удалось разобрать ответ DHL")
    shipments = data["shipments"] or []
    if not shipments:
        return None
    shipment = next((item for item in shipments if item.get("id") == parcel["number"]), shipments[0])
    current = shipment.get("status") or {}
    status = DHL_STATUS.get(current.get("statusCode"), "Update")
    events = events_from({
        "time": row.get("timestamp") or "",
        "description": plain(row.get("description") or row.get("status")),
        "location": (((row.get("location") or {}).get("address") or {}).get("addressLocality") or ""),
    } for row in [*(shipment.get("events") or []), current])
    return (status, events) if current or events else None


def dhl_public_tracking(parcel):
    number = parcel["number"]
    params = {"piececode": number, "noRedirect": "true", "language": "de"}
    url = "https://www.dhl.de/int-verfolgen/data/search?" + urlencode(params)
    headers = {**DHL_PUBLIC_HEADERS, "Referer": CARRIERS["dhl"][1].format(quote(number, safe=""))}
    try:
        data = get_json(url, headers)
    except (OSError, ValueError) as error:
        raise TrackingError("DHL не вернул статус. Попробуйте позже или нажмите «На сайте».") from error
    if not isinstance(data, dict):
        raise TrackingError("DHL вернул ответ в неизвестном формате.")
    if data.get("rateLimited") or data.get("isRateLimited"):
        raise TrackingError("DHL ограничил частоту запросов. Попробуйте позже.")
    shipments = data.get("sendungen")
    if not isinstance(shipments, list):
        raise TrackingError("DHL не вернул историю доставки. Проверьте статус через «На сайте».")
    shipment = next(
        (item for item in shipments if item.get("id") == number),
        shipments[0] if len(shipments) == 1 else {},
    )
    details = shipment.get("sendungsdetails") or {}
    history = details.get("sendungsverlauf") or {}
    summary = plain(history.get("kurzStatus") or history.get("status"))
    events = events_from({
        "time": row.get("datum") or "",
        "description": plain(row.get("status")),
        "location": plain(row.get("ort")),
    } for row in history.get("events") or [])

    if not (summary or events or details.get("istZugestellt")):
        return None
    status = "Update"
    lower = summary.casefold()
    if details.get("istZugestellt") is True:
        status = "Delivered"
    elif "zur abholung bereit" in lower or "abholbereit" in lower:
        status = "AvailableForPickup"
    elif "in zustellung" in lower or "für die zustellung verladen" in lower:
        status = "OutForDelivery"
    elif "elektronisch angekündigt" in lower:
        status = "InfoReceived"
    elif "weitertransport" in lower or "unterwegs" in lower:
        status = "InTransit"
    if summary and not events and not parcel.get("events"):
        events = [{"time": "", "description": summary, "location": ""}]
    return status, events


def load_state(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {"parcels": []}


def normalize_number(value):
    return re.sub(r"\s+", "", value).upper()


def detect_carrier(number):
    # DHL Paket uses JJD piece codes with 18 digits. Longer JJD codes can
    # belong to other DHL services, so leave those for manual selection.
    return "dhl" if re.fullmatch(r"JJD[0-9]{18}", number) else ""


def migrate(state):
    changed = "key" in state
    state.pop("key", None)
    for parcel in state["parcels"]:
        if isinstance(parcel["carrier"], int):
            changed = True
            parcel["carrier"] = LEGACY_CARRIERS.get(
                parcel.pop("resolved", None), LEGACY_CARRIERS.get(parcel["carrier"], "")
            )
            parcel.pop("error", None)
            if parcel.get("status") in ("Pending", "NotFound"):
                parcel.pop("status", None)
            if parcel.get("status") or parcel.get("events"):
                parcel["cached"] = True
        if not parcel["carrier"]:
            detected = detect_carrier(normalize_number(parcel["number"]))
            if detected:
                parcel["carrier"] = detected
                changed = True
    return changed


def save_state(path, state):
    output = tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False)
    temporary = Path(output.name)
    try:
        with output:
            json.dump(state, output, ensure_ascii=False)
            output.flush()
            os.fsync(output.fileno())
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def tracking_available(parcel, dhl_key):
    carrier = parcel["carrier"]
    return carrier in ("hermes", "dhl") or (carrier in DHL_SERVICES and bool(dhl_key))


def parcel_view(parcel, dhl_key):
    carrier = parcel["carrier"]
    name, page = CARRIERS.get(carrier, (parcel.get("carrierName") or "Перевозчик не выбран", ""))
    can_track = tracking_available(parcel, dhl_key)
    if can_track:
        hint = "Событий пока нет."
    elif carrier in DHL_SERVICES:
        hint = "Откройте сайт перевозчика или добавьте ключ DHL API для обновлений в приложении."
    elif not carrier:
        hint = "Укажите перевозчика, чтобы открыть страницу отслеживания."
    else:
        hint = "Текущий статус доступен на сайте перевозчика."
    return {
        "id": parcel["id"], "name": parcel["name"], "number": parcel["number"],
        "carrier": carrier, "carrierName": name, "postcode": parcel.get("postcode", ""),
        "url": page.format(quote(parcel["number"], safe="")),
        "copyForWebsite": bool(page) and "{}" not in page,
        "status": parcel.get("status", ""), "events": parcel.get("events", []),
        "checked": parcel.get("checked", ""), "error": parcel.get("error", ""),
        "cached": parcel.get("cached", False), "hint": hint,
        "canRefresh": can_track and parcel.get("status") != "Delivered",
    }


def refresh(parcels, dhl_key, parcel_id):
    next_dhl_request = 0
    dhl_error = ""
    for parcel in parcels:
        if (parcel_id and parcel["id"] != parcel_id) or not tracking_available(parcel, dhl_key):
            continue
        if parcel.get("status") == "Delivered":
            continue

        is_dhl = parcel["carrier"] in DHL_SERVICES
        parcel["error"] = ""
        try:
            if is_dhl:
                if dhl_error:
                    raise TrackingError(dhl_error)
                time.sleep(max(0, next_dhl_request - time.monotonic()))
                next_dhl_request = time.monotonic() + DHL_MIN_REQUEST_INTERVAL
                result = dhl_tracking(parcel, dhl_key) if dhl_key else dhl_public_tracking(parcel)
            else:
                result = hermes_tracking(parcel)
        except HTTPError as error:
            if error.code in (400, 404):
                result = None
            else:
                if is_dhl and error.code in (401, 403, 429):
                    dhl_error = ("DHL ограничил частоту запросов. Попробуйте позже." if error.code == 429
                                 else "DHL отклонил доступ. Проверьте ключ DHL API.")
                parcel["error"] = dhl_error if is_dhl and dhl_error else f"Перевозчик вернул ошибку HTTP {error.code}."
                continue
        except TrackingError as error:
            parcel["error"] = str(error)
            if parcel.get("events"):
                parcel["cached"] = True
            continue
        except OSError:
            parcel["error"] = "Не удалось связаться с перевозчиком."
            continue
        except (ValueError, TypeError, AttributeError):
            parcel["error"] = "Не удалось прочитать ответ перевозчика."
            continue

        if result is None:
            parcel["error"] = "Перевозчик пока не нашёл отправление. Проверьте номер или попробуйте позже."
            if not parcel.get("events") and not parcel.get("status"):
                parcel["status"] = "NotFound"
            continue

        parcel["status"], events = result
        if events:
            parcel["events"] = events
            parcel.pop("cached", None)
        parcel["checked"] = datetime.now(timezone.utc).isoformat(timespec="seconds")


def handle(state, request):
    parcels = state["parcels"]
    action = request["action"]
    if action == "list":
        return {"carriers": [{"code": "", "name": "Определить по трек-номеру"}] + [
            {"code": code, "name": name} for code, (name, _) in CARRIERS.items()
        ]}
    if action in ("add", "edit"):
        number = normalize_number(request["number"])
        carrier = request["carrier"]
        if action == "add" and not re.fullmatch(r"(?=[A-Z0-9-]*[A-Z0-9])[A-Z0-9-]{5,50}", number):
            raise TrackingError("Введите трек-номер из 5–50 латинских букв, цифр или дефисов.")
        if not carrier:
            carrier = detect_carrier(number)
        if carrier not in CARRIERS:
            raise TrackingError("По этому номеру перевозчик не определился. Выберите его из списка.")
        fields = {
            "carrier": carrier, "name": request["name"].strip()[:80],
            "postcode": request["postcode"].strip()[:12],
        }
        if action == "add":
            if any(parcel["number"] == number and parcel["carrier"] == carrier for parcel in parcels):
                raise TrackingError("Эта посылка уже есть в списке.")
            parcel = {"id": uuid4().hex, "number": number, **fields}
            parcels.insert(0, parcel)
        else:
            parcel = next((item for item in parcels if item["id"] == request["id"]), None)
            if not parcel:
                raise TrackingError("Посылка больше не в списке.")
            if any(item["id"] != parcel["id"] and item["number"] == parcel["number"]
                   and item["carrier"] == carrier for item in parcels):
                raise TrackingError("Эта посылка уже есть в списке.")
            if parcel["carrier"] != carrier and parcel["carrier"]:
                for field in ("status", "events", "checked", "cached"):
                    parcel.pop(field, None)
            parcel.pop("error", None)
            parcel.update(fields)
        return {"selectedId": parcel["id"]}
    if action == "remove":
        state["parcels"] = [parcel for parcel in parcels if parcel["id"] != request["id"]]
    elif action == "dhlKey":
        key = request["key"].strip()
        if key and not re.fullmatch(r"[!-~]{1,512}", key):
            raise TrackingError("Проверьте формат ключа DHL API.")
        state["dhlKey"] = key
        for parcel in parcels:
            if parcel["carrier"] in DHL_SERVICES:
                parcel.pop("error", None)
    elif action == "refresh":
        refresh(parcels, state.get("dhlKey", ""), request.get("id"))
    return {}


def main():
    try:
        request = json.loads(sys.stdin.readline())
        STATE_DIR.mkdir(mode=0o700, parents=True, exist_ok=True)
        path = STATE_DIR / "shipments.json"
        with (STATE_DIR / "shipments.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            state = load_state(path)
            migrated = migrate(state)
            response = handle(state, request)
            if migrated or request["action"] != "list":
                save_state(path, state)
            key = state.get("dhlKey", "")
            response["parcels"] = [parcel_view(parcel, key) for parcel in state["parcels"]]
            response["dhlConnected"] = bool(key)
    except TrackingError as error:
        response = {"error": str(error)}
    except (OSError, ValueError, KeyError, TypeError):
        response = {"error": "Не удалось прочитать данные отправлений или сохранить изменения."}
    print(json.dumps(response, ensure_ascii=False))


if __name__ == "__main__":
    main()
