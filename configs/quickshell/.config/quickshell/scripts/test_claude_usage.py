import importlib.util
import io
import tempfile
import unittest
from contextlib import redirect_stderr
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.error import HTTPError, URLError

spec = importlib.util.spec_from_file_location("claude_usage", Path(__file__).with_name("claude-usage.py"))
claude_usage = importlib.util.module_from_spec(spec)
spec.loader.exec_module(claude_usage)

NOW = datetime(2026, 12, 22, 12, tzinfo=timezone.utc)


def usage(session, session_reset, week, week_reset):
    return {
        "five_hour": {"utilization": session, "resets_at": session_reset},
        "seven_day": {"utilization": week, "resets_at": week_reset},
    }


class SummarizeTest(unittest.TestCase):
    def test_remaining_and_pace(self):
        result = claude_usage.summarize(
            usage(36.0, "2026-12-22T14:30:00+00:00", 29.0, "2026-12-26T00:00:00+00:00"), NOW)
        self.assertEqual((result["text"], result["primary"], result["secondary"]), ("64", 64, 71))
        self.assertEqual((result["primary_target"], result["secondary_target"]), (50, 50))
        self.assertEqual((result["primary_reset"], result["secondary_reset"]), ("2h 30m", "3d 12h"))
        self.assertFalse(result["burn_time"])

    def test_exhausted_week_counts_down_to_its_reset(self):
        result = claude_usage.summarize(
            usage(10.0, "2026-12-22T12:30:00+00:00", 100.0, "2026-12-24T15:00:00+00:00"), NOW)
        self.assertEqual((result["text"], result["color"]), ("2д3ч", "peach"))
        self.assertFalse(result["burn_time"])

    def test_idle_session_has_no_reset(self):
        result = claude_usage.summarize(usage(0.0, None, 5.0, "2026-12-24T15:00:00+00:00"), NOW)
        self.assertEqual((result["text"], result["primary_reset"]), ("100", "?"))
        self.assertIsNone(result["primary_target"])

    def test_missing_windows(self):
        self.assertEqual(claude_usage.summarize({"five_hour": None}, NOW)["primary"], 100)


class CacheTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "quickshell" / "claude-usage.json"
        self.usage = usage(36.0, "2026-12-22T12:30:00+00:00", 29.0, "2026-12-26T00:00:00+00:00")
        self.calls = 0

    def poll(self, seconds, result):
        def fetch():
            self.calls += 1
            if isinstance(result, Exception):
                raise result
            return result

        with redirect_stderr(io.StringIO()):
            return claude_usage.current_usage(NOW + timedelta(seconds=seconds), self.path, fetch)

    def rate_limit(self, retry_after="90"):
        error = HTTPError("https://example.invalid", 429, "limited", {"Retry-After": retry_after}, None)
        self.addCleanup(error.close)
        return error

    def test_fresh_cache_skips_the_api(self):
        self.poll(0, self.usage)
        self.assertEqual(self.poll(60, self.rate_limit()), self.usage)
        self.assertEqual(self.calls, 1)

    def test_rate_limit_keeps_last_value_and_waits(self):
        self.poll(0, self.usage)
        self.assertEqual(self.poll(180, self.rate_limit()), self.usage)
        self.assertEqual(self.poll(240, self.usage), self.usage)
        self.assertEqual(self.calls, 2)
        self.poll(300, self.usage)
        self.assertEqual(self.calls, 3)

    def test_rate_limit_without_cache(self):
        self.assertIsNone(self.poll(0, self.rate_limit(None)))
        self.assertIsNone(self.poll(60, self.usage))
        self.assertEqual(self.poll(180, self.usage), self.usage)

    def test_stale_value_is_dropped_after_window_reset(self):
        self.poll(0, self.usage)
        self.assertEqual(self.poll(1700, URLError("offline")), self.usage)
        self.assertIsNone(self.poll(1800, URLError("offline")))

    def test_login_error_is_not_hidden(self):
        self.poll(0, self.usage)
        with self.assertRaises(claude_usage.LoginError):
            self.poll(180, claude_usage.LoginError("expired"))

    def poll_expired(self, seconds, renews):
        state = {"expired": True}

        def fetch():
            if state["expired"]:
                raise claude_usage.ExpiredLoginError("expired")
            return self.usage

        def renew():
            self.calls += 1
            state["expired"] = not renews

        return claude_usage.current_usage(NOW + timedelta(seconds=seconds), self.path, fetch, renew)

    def test_expired_login_is_renewed(self):
        self.assertEqual(self.poll_expired(0, True), self.usage)
        self.assertEqual(self.calls, 1)

    def test_failed_renewal_is_reported_and_waits(self):
        for seconds in (0, 60, 120):
            with self.assertRaises(claude_usage.LoginError):
                self.poll_expired(seconds, False)
        self.assertEqual(self.calls, 1)
        self.assertEqual(self.poll_expired(180, True), self.usage)
        self.assertEqual(self.calls, 2)


if __name__ == "__main__":
    unittest.main()
