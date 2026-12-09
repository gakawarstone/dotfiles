#!/usr/bin/env python3
"""Small, read-only ActivityWatch summary for the Quickshell screen-time window."""

import argparse
import json
import sys
from bisect import bisect_right
from collections import defaultdict
from datetime import datetime, time, timedelta, timezone
from urllib.parse import quote, urlencode
from urllib.request import urlopen


BASE_URL = "http://127.0.0.1:5600/api/0"


def request(path, params=None):
    url = BASE_URL + path
    if params:
        url += "?" + urlencode(params)
    with urlopen(url, timeout=4) as response:
        return json.load(response)


def parse_time(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()


def boundaries(period, now):
    today = datetime.combine(now.date(), time.min, now.tzinfo)
    if period == "day":
        start = today
        steps = [start + timedelta(hours=i) for i in range(25)]
        labels = [f"{i:02d}:00" for i in range(24)]
    elif period == "week":
        start = today - timedelta(days=today.weekday())
        steps = [start + timedelta(days=i) for i in range(8)]
        labels = [step.strftime("%a") for step in steps[:-1]]
    elif period == "month":
        start = today.replace(day=1)
        next_month = start.replace(year=start.year + 1, month=1) if start.month == 12 else start.replace(month=start.month + 1)
        steps = []
        cursor = start
        while cursor <= next_month:
            steps.append(cursor)
            cursor += timedelta(days=1)
        labels = [str(step.day) for step in steps[:-1]]
    else:
        start = today.replace(month=1, day=1)
        steps = [start.replace(month=i) for i in range(1, 13)] + [start.replace(year=start.year + 1)]
        labels = [step.strftime("%b") for step in steps[:-1]]
    return start, steps, labels


def select_bucket(buckets, kind):
    candidates = [
        (bucket_id, meta)
        for bucket_id, meta in buckets.items()
        if bucket_id.startswith(f"aw-watcher-{kind}_")
        or meta.get("type") == ("currentwindow" if kind == "window" else "afkstatus")
    ]
    if not candidates:
        return None
    # Prefer this machine when old data from another host is present.
    import socket

    host = socket.gethostname()
    local = [item for item in candidates if item[1].get("hostname") == host]
    return max(local or candidates, key=lambda item: item[1].get("created", ""))[0]


def events(bucket_id, start, end, limit=-1):
    params = {"end": end.astimezone(timezone.utc).isoformat(), "limit": limit}
    if start is not None:
        params["start"] = start.astimezone(timezone.utc).isoformat()
    return request(f"/buckets/{quote(bucket_id, safe='')}/events", params)


def active_intervals(afk_events, lower, upper):
    intervals = []
    ordered = sorted(afk_events, key=lambda event: parse_time(event["timestamp"]))
    for index, event in enumerate(ordered):
        if event.get("data", {}).get("status") != "not-afk":
            continue
        beginning = max(lower, parse_time(event["timestamp"]))
        # awatcher reports idle state changes. Its current not-afk event can
        # have duration zero until the next transition, so use that transition
        # (or now) as the end of the active interval.
        ending = min(
            upper,
            parse_time(ordered[index + 1]["timestamp"]) if index + 1 < len(ordered) else upper,
        )
        if ending > beginning:
            intervals.append((beginning, ending))
    merged = []
    for beginning, ending in sorted(intervals):
        if merged and beginning <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], ending))
        else:
            merged.append((beginning, ending))
    return merged


def summarize(window_events, afk_events, steps, labels, now, use_afk):
    lower, upper = steps[0].timestamp(), min(now.timestamp(), steps[-1].timestamp())
    active = active_intervals(afk_events, lower, upper) if use_afk else [(lower, upper)]
    active_ends = [ending for _, ending in active]
    app_seconds = defaultdict(float)
    bucket_seconds = [0.0] * len(labels)
    current_app = ""
    latest_end = 0.0

    for event in window_events:
        app = str(event.get("data", {}).get("app") or "Unknown")
        beginning = max(lower, parse_time(event["timestamp"]))
        ending = min(upper, parse_time(event["timestamp"]) + float(event.get("duration", 0)))
        if ending <= beginning:
            continue
        if ending > latest_end:
            latest_end, current_app = ending, app
        for active_start, active_end in active[bisect_right(active_ends, beginning):]:
            if active_start >= ending:
                break
            left, right = max(beginning, active_start), min(ending, active_end)
            if right <= left:
                continue
            app_seconds[app] += right - left
            for index in range(len(labels)):
                segment_start = max(left, steps[index].timestamp())
                segment_end = min(right, steps[index + 1].timestamp())
                if segment_end > segment_start:
                    bucket_seconds[index] += segment_end - segment_start

    if latest_end < now.timestamp() - 15 or (use_afk and (not active or active[-1][1] < now.timestamp() - 15)):
        current_app = ""
    return {
        "status": "ok",
        "total_seconds": round(sum(app_seconds.values())),
        "current_app": current_app,
        "apps": [
            {"name": name, "seconds": round(seconds)}
            for name, seconds in sorted(app_seconds.items(), key=lambda pair: pair[1], reverse=True)[:20]
        ],
        "buckets": [
            {"label": label, "seconds": round(seconds)}
            for label, seconds in zip(labels, bucket_seconds)
        ],
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("period", choices=("day", "week", "month", "year"), nargs="?", default="day")
    args = parser.parse_args()
    # Naive local dates keep the correct UTC offset across DST boundaries when
    # timestamp() is called for each bucket edge.
    now = datetime.now()
    start, steps, labels = boundaries(args.period, now)
    try:
        buckets = request("/buckets/")
        window_id = select_bucket(buckets, "window")
        afk_id = select_bucket(buckets, "afk")
        if not window_id:
            print(json.dumps({"status": "no_data", "message": "Waiting for the app watcher"}))
            return
        window_events = events(window_id, start, now)
        afk_events = []
        if afk_id:
            afk_events = events(afk_id, None, start, limit=1) + events(afk_id, start, now)
        print(json.dumps(summarize(window_events, afk_events, steps, labels, now, afk_id is not None)))
    except Exception as error:
        print(json.dumps({"status": "error", "message": f"ActivityWatch unavailable: {error}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
