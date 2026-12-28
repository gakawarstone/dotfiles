"""Start the five-hour Codex limit window when none is running.

The window starts with the first request and not at a fixed time. This script
reads the limits from the Codex app server, which costs no usage. It sends one
short request only if no window is running, then checks that one has started.
"""

import argparse
import fcntl
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

MODEL = "gpt-6-luna"
EFFORT = "low"
FIVE_HOURS = 300
WEEK = 10080
# The reset time of a running window varies by up to 9 seconds between answers.
FRESH = 120
RECHECK = float(os.environ.get("CODEX_WINDOW_RECHECK", 30))
# Wi-Fi may still be connecting after the PC wakes up.
READ_DELAYS = (0, RECHECK / 2, RECHECK)
# No second request within this time, whatever the limits say.
PAUSE = 60 * 60

DISABLED = [
    "apps",
    "goals",
    "hooks",
    "image_generation",
    "model_catalog_in_context",
    "multi_agent",
    "plugins",
    "shell_tool",
    "unified_exec",
    "view_image",
]
SETTINGS = [
    f"model_reasoning_effort={EFFORT}",
    "project_doc_max_bytes=0",
    "skills.include_instructions=false",
    "include_apps_instructions=false",
    "include_collaboration_mode_instructions=false",
    "include_environment_context=false",
    "include_permissions_instructions=false",
]


class Failure(Exception):
    pass


def ask_app_server():
    process = subprocess.Popen(
        ["codex", "app-server", "--disable", "plugins", "--disable", "apps"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    timer = threading.Timer(30, process.kill)
    timer.start()

    def send(message):
        process.stdin.write(json.dumps(message) + "\n")
        process.stdin.flush()

    try:
        client = {"name": "codex-window", "version": "1"}
        send({"id": 1, "method": "initialize", "params": {"clientInfo": client}})
        for line in process.stdout:
            message = json.loads(line)
            if message.get("id") not in (1, 2):
                continue
            if "error" in message:
                raise Failure(message["error"].get("message", "unknown error"))
            if message["id"] == 2:
                return message["result"]
            send({"method": "initialized"})
            send({"id": 2, "method": "account/rateLimits/read"})
        raise Failure("the Codex app server gave no answer")
    except (AttributeError, KeyError, TypeError, ValueError, OSError) as error:
        raise Failure(f"unexpected answer: {type(error).__name__}") from error
    finally:
        timer.cancel()
        process.kill()
        process.communicate()


def read_limits():
    for delay in READ_DELAYS:
        time.sleep(delay)
        try:
            return ask_app_server()
        except Failure as error:
            failure = error
    raise Failure(f"Cannot read the Codex limits: {failure}")


def window(limits, minutes):
    snapshot = limits.get("rateLimits") or {}
    for name in ("primary", "secondary"):
        found = snapshot.get(name)
        if found and found.get("windowDurationMins") == minutes:
            return found
    return None


def is_running(limits):
    """Return whether the five-hour window runs, and the newest limits."""
    first = window(limits, FIVE_HOURS)
    if first is None:
        raise Failure("The Codex limits contain no five-hour window")
    now = time.time()
    reset = first.get("resetsAt")
    if reset is None:
        if first["usedPercent"] > 0:
            raise Failure("The five-hour window has usage but no reset time")
        return False, limits
    if reset <= now:
        return False, limits
    if first["usedPercent"] > 0 or reset - now < FIVE_HOURS * 60 - FRESH:
        return True, limits

    # A full window has either just started, or has not started and its reset
    # time moves with the clock. A second look tells them apart.
    time.sleep(RECHECK)
    limits = read_limits()
    second = window(limits, FIVE_HOURS)
    if second is None or second.get("resetsAt") is None:
        raise Failure("The Codex limits changed between two reads")
    moved = second["resetsAt"] - reset
    return second["usedPercent"] > 0 or moved < (time.time() - now) / 2, limits


def is_exhausted(limits):
    snapshot = limits.get("rateLimits") or {}
    allowed = limits.get("ordinaryUsageAllowed")
    if allowed is False or snapshot.get("rateLimitReachedType"):
        return True
    week = window(limits, WEEK)
    if week is None:
        if allowed:
            return False
        raise Failure("The Codex limits contain no weekly window")
    return week["usedPercent"] >= 100


def send_request():
    with tempfile.TemporaryDirectory(prefix="codex-window-") as directory:
        empty = Path(directory) / "empty"
        empty.mkdir()
        instructions = Path(directory) / "instructions.md"
        instructions.write_text("Reply with one word.\n")
        command = ["codex", "exec", "--json", "--ephemeral", "--ignore-user-config"]
        command += ["--ignore-rules", "--skip-git-repo-check", "--no-subagents"]
        command += ["--sandbox", "read-only", "--web-search", "disabled"]
        command += ["--cd", str(empty), "--model", MODEL]
        for setting in [*SETTINGS, f"model_instructions_file={instructions}"]:
            command += ["-c", setting]
        for feature in DISABLED:
            command += ["--disable", feature]
        try:
            result = subprocess.run(
                [*command, "hi"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
                timeout=180,
            )
        except subprocess.TimeoutExpired as error:
            raise Failure("The Codex request took too long") from error
    usage = None
    for line in result.stdout.splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if event.get("type") == "turn.completed":
            usage = event.get("usage") or {}
    if result.returncode != 0 or usage is None:
        raise Failure(f"The Codex request failed with exit code {result.returncode}")
    tokens = usage.get("input_tokens"), usage.get("output_tokens")
    print("Sent one request: {} input and {} output tokens".format(*tokens))


def load(path):
    """Return the time of the last request and whether it started a window."""
    try:
        state = json.loads(path.read_text())
        return float(state["sent"]), bool(state["started"])
    except FileNotFoundError:
        return 0.0, True
    except (KeyError, TypeError, ValueError) as error:
        raise Failure(f"Unreadable state in {path}, delete it to continue") from error


def save(path, sent, started):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps({"sent": sent, "started": started}) + "\n")
    temporary.replace(path)


def run(path, dry_run):
    running, limits = is_running(read_limits())
    if running:
        reset = window(limits, FIVE_HOURS)["resetsAt"]
        print(f"The window runs until {time.strftime('%F %R', time.localtime(reset))}")
        return
    if is_exhausted(limits):
        print("No window is running, but the Codex limit is used up")
        return

    sent, started = load(path)
    # A clock set back does not extend the pause.
    if 0 <= time.time() - sent < PAUSE:
        message = "No window is running, but the last request was under an hour ago"
        if started:
            print(message)
            return
        raise Failure(f"{message} and failed")
    if dry_run:
        print("No window is running, a request would be sent")
        return

    # Written first, so a crash cannot lead to a second request.
    sent = time.time()
    save(path, sent, False)
    send_request()
    if not is_running(read_limits())[0]:
        raise Failure("The request did not start a window")
    save(path, sent, True)
    print("The window has started")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--dry-run", action="store_true", help="only report, never send a request"
    )
    args = parser.parse_args()

    state_home = os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state"
    directory = Path(state_home) / "codex-window"
    directory.mkdir(parents=True, exist_ok=True)
    with open(directory / "lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("Another run is active")
            return 0
        try:
            run(directory / "state.json", args.dry_run)
        except Failure as error:
            print(error, file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
