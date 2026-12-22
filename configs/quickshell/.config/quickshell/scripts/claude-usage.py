#!/usr/bin/env python3
import json
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from usage_common import format_countdown, format_reset, pace_target


FETCH_ATTEMPTS = 3
SESSION_SECONDS = 5 * 3600
WEEK_SECONDS = 7 * 86400


class LoginError(Exception):
    pass


def load_token():
    try:
        credentials = json.loads((Path.home() / ".claude" / ".credentials.json").read_text())
    except FileNotFoundError:
        raise LoginError("Not signed in to Claude Code") from None

    oauth = credentials.get("claudeAiOauth") or {}
    if not oauth.get("accessToken"):
        raise LoginError("Not signed in to Claude Code")
    # Refresh tokens rotate. Refreshing here could sign a running Claude Code
    # out, so leave that to Claude Code itself.
    if (oauth.get("expiresAt") or 0) / 1000 <= time.time():
        raise LoginError("Login expired. Open Claude Code")
    return oauth["accessToken"]


def fetch_usage():
    request = Request(
        "https://api.anthropic.com/api/oauth/usage",
        headers={
            "Authorization": f"Bearer {load_token()}",
            "anthropic-beta": "oauth-2025-04-20",
            "Accept": "application/json",
            "User-Agent": "quickshell-claude-usage",
        },
    )
    try:
        with urlopen(request, timeout=10) as response:
            return json.loads(response.read().decode("utf-8"))
    except HTTPError as error:
        if error.code == 401:
            raise LoginError("Login expired. Open Claude Code") from None
        raise


def fetch_with_retries():
    for attempt in range(FETCH_ATTEMPTS):
        try:
            return fetch_usage()
        except HTTPError as error:
            # Retrying a rate limit immediately only prolongs it.
            if error.code < 500 or attempt + 1 == FETCH_ATTEMPTS:
                raise
        except (URLError, OSError):
            if attempt + 1 == FETCH_ATTEMPTS:
                raise
        time.sleep(0.5 * (attempt + 1))


def parse_window(window, now):
    window = window or {}
    resets_at = window.get("resets_at")
    seconds = None
    if resets_at:
        seconds = max(0, int((datetime.fromisoformat(resets_at) - now).total_seconds()))
    return {"used_percent": window.get("utilization"), "reset_after_seconds": seconds}


def summarize(usage, now):
    primary = parse_window(usage.get("five_hour"), now)
    secondary = parse_window(usage.get("seven_day"), now)
    windows = (primary, secondary)
    left = [max(0, 100 - round(window["used_percent"] or 0)) for window in windows]
    primary_reset = primary["reset_after_seconds"]
    exhausted = 0 in left

    text = str(left[0])
    if exhausted:
        resets = [window["reset_after_seconds"] for window, value in zip(windows, left) if value == 0]
        text = "0" if None in resets else format_countdown(max(resets))

    return {
        "ok": True,
        "text": text,
        "burn_time": not exhausted and primary_reset is not None and primary_reset <= 3600,
        "color": "peach" if exhausted else "green",
        "primary": left[0],
        "secondary": left[1],
        "primary_target": pace_target(primary, SESSION_SECONDS),
        "secondary_target": pace_target(secondary, WEEK_SECONDS),
        "primary_reset": format_reset(primary_reset),
        "secondary_reset": format_reset(secondary["reset_after_seconds"]),
    }


def main():
    try:
        result = summarize(fetch_with_retries(), datetime.now(timezone.utc))
    except LoginError as error:
        result = {"ok": False, "detail": str(error)}
    except (OSError, ValueError) as error:
        print(f"Claude usage unavailable: {type(error).__name__}: {error}", file=sys.stderr)
        result = {"ok": False}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
