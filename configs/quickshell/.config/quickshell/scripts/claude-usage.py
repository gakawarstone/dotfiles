#!/usr/bin/env python3
import json
import os
import subprocess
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
# Slightly under three minutes, so every third one-minute poll hits the API.
FRESH_SECONDS = 170
STALE_SECONDS = 3600
DEFAULT_BACKOFF_SECONDS = 180
RENEW_BACKOFF_SECONDS = 180
CACHE_PATH = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "quickshell" / "claude-usage.json"


class LoginError(Exception):
    pass


class ExpiredLoginError(LoginError):
    pass


def load_token():
    try:
        credentials = json.loads((Path.home() / ".claude" / ".credentials.json").read_text())
    except FileNotFoundError:
        raise LoginError("Not signed in to Claude Code") from None

    oauth = credentials.get("claudeAiOauth") or {}
    if not oauth.get("accessToken"):
        raise LoginError("Not signed in to Claude Code")
    if (oauth.get("expiresAt") or 0) / 1000 <= time.time():
        raise ExpiredLoginError("Login expired. Open Claude Code")
    return oauth["accessToken"]


def renew_login():
    """Let Claude Code renew its own login.

    Refresh tokens rotate, so refreshing here could sign a running Claude Code
    out. Looking up a missing MCP server makes Claude Code renew and save the
    token without calling a model or starting any servers. "auth status" is not
    safe for this: older versions exit before saving the rotated token.
    """
    try:
        subprocess.run(
            ["claude", "mcp", "get", "quickshell-renew-login"],
            cwd=Path.home(),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=60,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"Claude login not renewed: {error}", file=sys.stderr)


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


def read_cache(path):
    try:
        cache = json.loads(path.read_text())
    except (OSError, ValueError):
        return {}
    return cache if isinstance(cache, dict) else {}


def write_cache(path, cache):
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(cache))
        temporary.replace(path)
    except OSError as error:
        print(f"Claude usage cache not saved: {error}", file=sys.stderr)


def cached_usage(cache, now, max_age):
    usage = cache.get("usage")
    if not usage or not 0 <= now.timestamp() - cache.get("fetched_at", 0) < max_age:
        return None
    # Once a window has reset, its cached percentage no longer means anything.
    for name in ("five_hour", "seven_day"):
        resets_at = (usage.get(name) or {}).get("resets_at")
        if resets_at and datetime.fromisoformat(resets_at) <= now:
            return None
    return usage


def retry_delay(error):
    try:
        return max(1, int(error.headers.get("Retry-After")))
    except (TypeError, ValueError):
        return DEFAULT_BACKOFF_SECONDS


def current_usage(now, path=CACHE_PATH, fetch=fetch_with_retries, renew=renew_login):
    """Usage from the API or, while it is fresh or the API is failing, the cache."""
    cache = read_cache(path)
    usage = cached_usage(cache, now, FRESH_SECONDS)
    if usage:
        return usage

    stale = cached_usage(cache, now, STALE_SECONDS)
    if now.timestamp() < cache.get("retry_at", 0):
        return stale

    try:
        try:
            usage = fetch()
        except ExpiredLoginError:
            if now.timestamp() < cache.get("renew_at", 0):
                raise
            cache["renew_at"] = now.timestamp() + RENEW_BACKOFF_SECONDS
            write_cache(path, cache)
            renew()
            usage = fetch()
    except OSError as error:
        print(f"Claude usage unavailable: {type(error).__name__}: {error}", file=sys.stderr)
        if isinstance(error, HTTPError) and error.code == 429:
            write_cache(path, {**cache, "retry_at": now.timestamp() + retry_delay(error)})
        return stale
    write_cache(path, {"usage": usage, "fetched_at": now.timestamp()})
    return usage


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
        now = datetime.now(timezone.utc)
        usage = current_usage(now)
        result = summarize(usage, now) if usage else {"ok": False}
    except LoginError as error:
        result = {"ok": False, "detail": str(error)}
    except ValueError as error:
        print(f"Claude usage unavailable: {type(error).__name__}: {error}", file=sys.stderr)
        result = {"ok": False}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
