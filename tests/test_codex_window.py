import fcntl
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "nix/home/gws/services/codex-window.py"
FIVE_HOURS = 5 * 60 * 60

# "reads" holds one answer per read, and the last one repeats. After a request
# the fake uses "after" instead. A "moving" window resets five hours from now.
FAKE_CODEX = """#!{python}
import json, os, sys, time
root = os.environ["FAKE_CODEX"]
data = json.load(open(root + "/data.json"))
args = sys.argv[1:]
sent = os.path.exists(root + "/requests")
if args[0] == "exec":
    with open(root + "/requests", "a") as requests:
        requests.write(json.dumps([args, os.listdir(args[args.index("--cd") + 1])]) + "\\n")
    if data.get("exec"):
        sys.exit(data["exec"])
    print(json.dumps({"type": "turn.completed", "usage": {"input_tokens": 5, "output_tokens": 1}}))
    sys.exit()
assert args[0] == "app-server", args
with open(root + "/reads", "a") as reads:
    reads.write("x")
count = os.path.getsize(root + "/reads")
answers = data["after"] if sent else data["reads"]
answer = answers[min(count, len(answers)) - 1]
for line in sys.stdin:
    message = json.loads(line)
    if message["method"] == "initialize":
        print(json.dumps({"id": message["id"], "result": {}}), flush=True)
    if message["method"] == "account/rateLimits/read":
        if answer is None:
            print(json.dumps({"id": message["id"], "error": {"message": "offline"}}), flush=True)
            continue
        primary = answer["rateLimits"]["primary"]
        if primary and primary["resetsAt"] == "moving":
            primary["resetsAt"] = time.time() + 5 * 60 * 60
        print(json.dumps({"method": "other/notification"}), flush=True)
        print(json.dumps({"id": message["id"], "result": answer}), flush=True)
"""


def limits(used=0, reset="moving", week=10, allowed=True, reached=None):
    return {
        "ordinaryUsageAllowed": allowed,
        "rateLimits": {
            "primary": {
                "usedPercent": used,
                "windowDurationMins": 300,
                "resetsAt": reset,
            },
            "secondary": week is not None
            and {
                "usedPercent": week,
                "windowDurationMins": 10080,
                "resetsAt": int(time.time()) + 86400,
            }
            or None,
            "rateLimitReachedType": reached,
        },
    }


class CodexWindowTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        fake = self.root / "codex"
        fake.write_text(FAKE_CODEX.replace("{python}", sys.executable))
        fake.chmod(0o755)
        self.state = self.root / "state/codex-window/state.json"
        self.state.parent.mkdir(parents=True)
        self.now = int(time.time())
        self.started = limits(0, self.now + FIVE_HOURS)

    def run_script(self, *reads, after=None, status=0, args=(), **data):
        data |= {"reads": reads, "after": after or [self.started]}
        (self.root / "data.json").write_text(json.dumps(data))
        environment = {
            **os.environ,
            "PATH": f"{self.root}:{os.environ['PATH']}",
            "FAKE_CODEX": str(self.root),
            "XDG_STATE_HOME": str(self.root / "state"),
            "CODEX_WINDOW_RECHECK": "0.4",
        }
        result = subprocess.run(
            [sys.executable, "-B", SCRIPT, *args],
            env=environment,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        self.assertEqual(bool(result.stderr), bool(status))
        return result.stdout + result.stderr

    def requests(self):
        path = self.root / "requests"
        return path.read_text().splitlines() if path.exists() else []

    def write_state(self, age, started):
        self.state.write_text(json.dumps({"sent": self.now - age, "started": started}))

    def test_running_window_sends_nothing(self):
        for running in (
            limits(5, self.now + 60),
            limits(0, self.now + FIVE_HOURS - 600),
            limits(100, self.now + 600),
            # Just started, so only the second read shows that it is running.
            limits(0, self.now + FIVE_HOURS),
        ):
            with self.subTest(running=running["rateLimits"]["primary"]):
                self.assertIn("runs until", self.run_script(running))
        self.assertEqual(self.requests(), [])

    def test_window_that_has_not_started_gets_one_request(self):
        for idle in (limits(), limits(80, self.now - 60), limits(0, None)):
            with self.subTest(idle=idle["rateLimits"]["primary"]):
                for name in ("requests", "reads", "state/codex-window/state.json"):
                    (self.root / name).unlink(missing_ok=True)
                self.assertIn("has started", self.run_script(idle))
                [request] = map(json.loads, self.requests())
                args, directory = request
                self.assertEqual(args[args.index("--model") + 1], "gpt-6-luna")
                self.assertIn("model_reasoning_effort=low", args)
                self.assertIn("--ephemeral", args)
                self.assertIn("--ignore-user-config", args)
                self.assertEqual(directory, [])
                self.assertTrue(json.loads(self.state.read_text())["started"])

    def test_failed_request_pauses_for_an_hour(self):
        self.run_script(limits(), exec=1, status=1)
        self.assertEqual(len(self.requests()), 1)
        # Stays failed, but sends nothing.
        self.run_script(limits(), after=[limits()], status=1)
        self.assertEqual(len(self.requests()), 1)
        self.write_state(3601, False)
        (self.root / "requests").rename(self.root / "earlier")
        self.run_script(limits())
        self.assertEqual(len(self.requests()), 1)

    def test_request_without_a_window_fails(self):
        self.assertIn(
            "did not start", self.run_script(limits(), after=[limits()], status=1)
        )
        self.assertFalse(json.loads(self.state.read_text())["started"])

    def test_no_second_request_after_a_success(self):
        self.write_state(600, True)
        self.assertIn("under an hour", self.run_script(limits()))
        self.assertEqual(self.requests(), [])

    def test_exhausted_limit_sends_nothing(self):
        for exhausted in (
            limits(week=100),
            limits(allowed=False),
            limits(reached="rate_limit_reached"),
        ):
            self.assertIn("used up", self.run_script(exhausted))
        self.assertEqual(self.requests(), [])

    def test_unknown_limits_fail_without_a_request(self):
        no_window = limits()
        no_window["rateLimits"]["primary"] = None
        for unknown in (
            None,
            no_window,
            limits(5, None),
            limits(week=None, allowed=None),
        ):
            self.run_script(unknown, status=1)
        self.assertEqual(self.requests(), [])

    def test_read_is_retried(self):
        self.run_script(None, limits(5, self.now + 60))
        self.assertEqual((self.root / "reads").read_text(), "xx")

    def test_unreadable_state_sends_nothing(self):
        self.state.write_text("{")
        self.run_script(limits(), status=1)
        self.assertEqual(self.requests(), [])

    def test_dry_run_sends_nothing(self):
        self.assertIn("would be sent", self.run_script(limits(), args=["--dry-run"]))
        self.assertEqual(self.requests(), [])
        self.assertFalse(self.state.exists())

    def test_parallel_run_does_nothing(self):
        with open(self.state.parent / "lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertIn("Another run", self.run_script(limits()))
        self.assertFalse((self.root / "reads").exists())


if __name__ == "__main__":
    unittest.main()
