"""Formatting shared by the Codex and Claude usage pollers."""


def format_reset(seconds):
    if seconds is None:
        return "?"

    if seconds <= 0:
        return "now"

    minutes = (seconds + 59) // 60
    if minutes < 60:
        return f"{minutes}m"

    hours = minutes // 60
    remaining_minutes = minutes % 60
    if hours < 48:
        if remaining_minutes:
            return f"{hours}h {remaining_minutes}m"
        return f"{hours}h"

    days, hours = divmod(hours, 24)
    return f"{days}d {hours}h" if hours else f"{days}d"


def format_countdown(seconds):
    if seconds < 60:
        return "<1м"
    minutes = (seconds + 59) // 60
    if minutes < 60:
        return f"{minutes}м"
    hours, minutes = divmod(minutes, 60)
    if hours < 24:
        return f"{hours}ч" + (f"{minutes}м" if minutes else "")
    days, hours = divmod(hours, 24)
    return f"{days}д" + (f"{hours}ч" if hours else "")


def pace_target(window, default_seconds):
    remaining = window.get("reset_after_seconds")
    duration = window.get("limit_window_seconds") or default_seconds
    if remaining is None or window.get("used_percent") is None or duration <= 0:
        return None
    return max(0, min(100, round(100 * remaining / duration)))
