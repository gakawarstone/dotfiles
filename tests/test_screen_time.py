"""Check that the Blood screen-time prints the same reports as the Python fallback."""

from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import random
import shutil
import socket
import subprocess
import sys
import threading
import unittest
from urllib.parse import parse_qs, urlsplit

SCRIPT = Path(__file__).parents[1] / "packages/screen-time/screen-time.py"
PROGRAM = shutil.which("screen-time")
HOST = socket.gethostname()
WINDOW = f"aw-watcher-window_{HOST}"
AFK = f"aw-watcher-afk_{HOST}"


def history():
    """Focus changes and idle changes from 400 days ago until an hour ago, newest first."""
    noise = random.Random(1)
    apps = ["foot", "zen", "Télégram", "", *(f"app{i}" for i in range(25))]
    end = datetime.now(timezone.utc) - timedelta(hours=1)
    windows, afk = [], []
    at = end - timedelta(days=400)
    while at < end:
        length = noise.uniform(1, 7200)
        data = {"app": noise.choice(apps), "title": "a title"}
        windows.append({"id": len(windows), "timestamp": at.isoformat(), "duration": round(length), "data": data})
        if noise.random() < 0.3:
            status = noise.choice(["afk", "not-afk"])
            afk.append({"timestamp": at.isoformat(), "duration": 0, "data": {"status": status}})
        at += timedelta(seconds=length)
    # An open active span would end at the time of the run, which differs between the programs.
    afk.append({"timestamp": end.isoformat(), "duration": 0.0, "data": {"status": "afk"}})
    return {WINDOW: windows[::-1], AFK: afk[::-1]}


class Server(BaseHTTPRequestHandler):
    buckets = {}
    events = {}

    def do_GET(self):
        url = urlsplit(self.path)
        if url.path == "/api/0/buckets/":
            answer = self.buckets
        else:
            query = {key: values[0] for key, values in parse_qs(url.query).items()}
            start, end = (
                datetime.fromisoformat(query[key]) if key in query else None for key in ("start", "end")
            )
            answer = [
                event for event in self.events[url.path.split("/")[4]]
                if (moment := datetime.fromisoformat(event["timestamp"])) <= end
                and (start is None or moment + timedelta(seconds=event["duration"]) >= start)
            ]
            if int(query["limit"]) >= 0:
                answer = answer[:int(query["limit"])]
        body = json.dumps(answer).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *_):
        pass


def report(command, period):
    result = subprocess.run([*command, period], stdout=subprocess.PIPE, text=True, timeout=30)
    return result.returncode, json.loads(result.stdout)


@unittest.skipUnless(PROGRAM, "screen-time is not in PATH")
class ScreenTimeTest(unittest.TestCase):
    def setUp(self):
        try:
            server = ThreadingHTTPServer(("127.0.0.1", 5600), Server)
        except OSError:
            self.skipTest("port 5600 is in use, probably by ActivityWatch")
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        Server.events = history()
        Server.buckets = {
            WINDOW: {"type": "currentwindow", "hostname": HOST, "created": "2025-01-01T00:00:00Z"},
            "aw-watcher-window_old": {"type": "currentwindow", "hostname": "old", "created": "2026-01-01T00:00:00Z"},
            AFK: {"type": "afkstatus", "hostname": HOST, "created": None},
        }

    def reports(self, period):
        python = report([sys.executable, "-B", str(SCRIPT)], period)
        blood = report([PROGRAM], period)
        self.assertEqual(python, blood)
        return blood

    def test_programs_print_the_same_reports(self):
        for period in ("day", "week", "month", "year"):
            with self.subTest(period=period):
                code, data = self.reports(period)
                self.assertEqual((code, data["status"]), (0, "ok"))

    def test_all_time_counts_without_an_idle_watcher(self):
        del Server.buckets[AFK]
        self.assertEqual(self.reports("year")[1]["status"], "ok")

    def test_no_data_without_a_window_watcher(self):
        Server.buckets = {}
        self.assertEqual(self.reports("day")[1]["status"], "no_data")


@unittest.skipUnless(PROGRAM, "screen-time is not in PATH")
class UnavailableTest(unittest.TestCase):
    def test_a_missing_server_is_an_error(self):
        with socket.socket() as probe:
            if probe.connect_ex(("127.0.0.1", 5600)) == 0:
                self.skipTest("ActivityWatch is running")
        code, data = report([PROGRAM], "day")
        self.assertEqual((code, data["status"]), (1, "error"))


if __name__ == "__main__":
    unittest.main()
