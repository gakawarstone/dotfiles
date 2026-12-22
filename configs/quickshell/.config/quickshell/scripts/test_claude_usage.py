import importlib.util
import unittest
from datetime import datetime, timezone
from pathlib import Path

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


if __name__ == "__main__":
    unittest.main()
