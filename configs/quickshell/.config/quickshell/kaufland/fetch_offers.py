#!/usr/bin/env python3
"""Read the published offers for a German Kaufland store."""

import argparse
from datetime import date
from html import unescape
import json
import re
import sys
from urllib.parse import urlsplit
from urllib.request import urlopen

SITE = "https://filiale.kaufland.de"
DEFAULT_STORE = "DE5083"
TEMPLATE = re.compile(r'\{\s*"component"\s*:\s*"OfferTemplate"\s*,')
MAX_PAGE_BYTES = 16 * 1024 * 1024

CATEGORY_NAMES = {
    "Obst, Gemüse, Pflanzen": "Овощи, фрукты и растения",
    "Fleisch, Geflügel, Wurst": "Мясо, птица и колбасы",
    "Fisch": "Рыба",
    "Molkereiprodukte, Fette": "Молочные продукты",
    "Tiefkühlkost": "Замороженные продукты",
    "Feinkost, Konserven": "Деликатесы и консервы",
    "Grundnahrungsmittel": "Бакалея",
    "Kaffee, Tee, Süßwaren, Knabberartikel": "Кофе, чай, сладости и снеки",
    "Getränke, Spirituosen": "Напитки",
    "Drogerie, Tiernahrung": "Бытовая химия и зоотовары",
    "Elektro, Büro, Medien": "Электроника и офис",
    "Heim, Haus": "Товары для дома",
    "Bekleidung, Auto, Freizeit, Spiel": "Одежда, авто и досуг",
    "Bäckerei": "Выпечка",
}


def read_url(url):
    with urlopen(url, timeout=12) as response:
        body = response.read(MAX_PAGE_BYTES + 1)
    if len(body) > MAX_PAGE_BYTES:
        raise ValueError("Ответ Kaufland слишком большой")
    return body.decode("utf-8")


def clean(value):
    return " ".join(unescape(value or "").split())


def price(value):
    return clean(value).rstrip("*").strip()


def thumbnail(value):
    url = urlsplit(value or "")
    if url.scheme == "https" and url.hostname in {"kaufland.media.schwarz", "media.kaufland.com"}:
        return value
    return ""


def product_images(raw):
    urls = [raw.get("listImage"), *(raw.get("detailImages") or [])]
    return list(dict.fromkeys(url for url in map(thumbnail, urls) if url))


def unit_price(value):
    return re.sub(r"(?<=\d)\.(?=\d)", ",", price(value))


def extract_offers(props, start, end):
    offers = {}
    for cycle in props["offerData"]["cycles"]:
        for category in cycle["categories"]:
            category_name = clean(category["displayName"])
            for raw in category["offers"]:
                sales_from = raw["salesFrom"]
                sales_to = raw["salesTo"]
                if sales_from > end or sales_to < start:
                    continue

                offer_id = raw["offerId"]
                if offer_id not in offers:
                    title = clean(" ".join(filter(None, [raw.get("title"), raw.get("subtitle")])))
                    regular_price = price(raw.get("formattedPrice"))
                    card_price = price(raw.get("loyaltyFormattedPrice"))
                    if not title or not (regular_price or card_price):
                        continue
                    show_discount = raw["label"] in {"halfPrice", "reducedPrice"} and not raw.get("showPriceOnly")
                    offers[offer_id] = {
                        "name": title,
                        "article": raw.get("klNr", ""),
                        "sourceCategory": category["name"],
                        "unit": clean(raw.get("unit")),
                        "from": sales_from,
                        "to": sales_to,
                        "price": regular_price,
                        "cardPrice": card_price,
                        "oldPrice": price(raw.get("formattedOldPrice")) if show_discount else "",
                        "discount": raw["discount"] if show_discount else 0,
                        "basePrice": unit_price(raw.get("formattedBasePrice")),
                        "cardBasePrice": unit_price(raw.get("loyaltyFormattedBasePrice")),
                        "image": thumbnail(raw.get("listImage")),
                        "images": product_images(raw),
                        "categories": [],
                        "featured": False,
                        "multiBuy": False,
                        "limited": raw["label"] == "limitedSupply",
                        "hasTerms": "*" in (raw.get("formattedPrice") or ""),
                    }

                offer = offers[offer_id]
                if category["main"] or category_name == "Bäckerei":
                    label = CATEGORY_NAMES.get(category_name, category_name)
                    if label not in offer["categories"]:
                        offer["categories"].append(label)
                offer["featured"] |= "Foodknueller" in category["name"]
                offer["multiBuy"] |= "MultiBuy" in category["name"]

    for offer in offers.values():
        if not offer["categories"]:
            offer["categories"].append("Остальные акции")

    ordered = sorted(offers.values(), key=lambda offer: (not offer["featured"], offer["from"]))
    for offer in ordered:
        del offer["featured"]
    return ordered


def load_offers(store_id, week_start):
    info = json.loads(read_url(f"{SITE}/.klstorebygeo.storeName={store_id}.json"))
    if info.get("n") != store_id:
        raise ValueError(f"Филиал {store_id} не найден")

    source = f"{SITE}/angebote/uebersicht.storeName={store_id}.html"
    page = read_url(source)
    match = TEMPLATE.search(page)
    if match is None:
        raise ValueError("На странице Kaufland не найден список акций")

    data, _ = json.JSONDecoder().raw_decode(page, match.start())
    props = data["props"]
    dates = props["weekData"]
    weeks = [dates[key] for key in ("currentWeekDates", "nextWeekDates") if dates.get(key)]
    week = next((week for week in weeks if not week_start or week[0] == week_start), None)
    if week is None:
        raise ValueError("У Kaufland нет опубликованных акций на эту неделю")

    offers = extract_offers(props, week[0], week[-1])
    if not offers:
        raise ValueError("Kaufland ещё не опубликовал акции на эту неделю")

    return {
        "store": store_id,
        "storeName": clean(info["cn"]),
        "address": clean(info["sn"]),
        "start": week[0],
        "end": week[-1],
        "source": source,
        "offers": offers,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--store", default=DEFAULT_STORE, help="German branch ID, e.g. DE5083")
    parser.add_argument("--week", type=date.fromisoformat, help="Published week start, YYYY-MM-DD")
    args = parser.parse_args()
    store_id = args.store.upper().strip().removeprefix("DE")
    if not re.fullmatch(r"[0-9]{4}", store_id):
        parser.error("Укажите четырёхзначный номер филиала, например DE5083")

    try:
        payload = load_offers("DE" + store_id, args.week.isoformat() if args.week else None)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(error, file=sys.stderr)
        return 1

    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
