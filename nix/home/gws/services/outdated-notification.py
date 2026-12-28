"""Notify when the installed dotfiles are more than a day behind master.

`check` compares the commit recorded in the generation with GitHub, using a small
bare clone without file contents. `show` runs in its own unit, because it waits
for a click on the notification.
"""

import argparse
import datetime
import json
import os
import subprocess
import sys
import textwrap
import time
from pathlib import Path

DAY = 24 * 60 * 60
URL = "https://github.com/gakawarstone/dotfiles"
UPGRADE = "make -C ~/dotfiles upgrade"
UNIT = "dotfiles-outdated-notification"


def xdg(variable, default):
    return Path(os.environ.get(variable) or Path.home() / default)


def git(*args, check=True):
    environment = {
        **os.environ,
        # Personal settings could rewrite the URL or ask for a password.
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_NOSYSTEM": "1",
        "GIT_TERMINAL_PROMPT": "0",
        # Comparing needs no file contents. Never download them one by one.
        "GIT_NO_LAZY_FETCH": "1",
    }
    options = ["-c", "http.lowSpeedLimit=1000", "-c", "http.lowSpeedTime=30"]
    options += ["-c", "maintenance.autoDetach=false"]
    return subprocess.run(
        ["git", *options, *args],
        check=check,
        env=environment,
        stdout=subprocess.PIPE,
        text=True,
        timeout=600,
    )


def fetch(repository, url):
    if repository.exists():
        refspec = "+refs/heads/master:refs/heads/master"
        git("-C", repository, "fetch", "--quiet", "--no-tags", "origin", refspec)
        return
    repository.parent.mkdir(parents=True, exist_ok=True)
    options = ["--bare", "--filter=blob:none", "--single-branch", "--no-tags"]
    git("clone", "--quiet", *options, "--branch=master", url, repository)


def mainline(repository, revisions, ignored=()):
    """Return (time, title) of the commits made on master itself, newest first.

    A merge counts from the time it reached master, not from its older commits.
    """
    paths = ["--", ":/", *(f":(exclude,glob){path}" for path in ignored)]
    output = git(
        *("-C", repository, "log", "--first-parent", "--no-renames", "-z"),
        *("--format=%ct%n%s%n%b", revisions),
        *(paths if ignored else ()),
    ).stdout
    commits = []
    for entry in filter(None, output.split("\0")):
        timestamp, subject, *body = entry.split("\n")
        # GitHub puts the title of the pull request below its own subject.
        if subject.startswith("Merge pull request "):
            subject = next(filter(None, body), subject)
        commits.append((int(timestamp), subject))
    return commits


def plural(number, one, few, many):
    if number % 10 == 1 and number % 100 != 11:
        form = one
    elif number % 10 in (2, 3, 4) and number % 100 not in (12, 13, 14):
        form = few
    else:
        form = many
    return f"{number} {form}"


def contains(repository, commit):
    known = git("-C", repository, "cat-file", "-e", f"{commit}^{{commit}}", check=False)
    if known.returncode:
        return False
    result = git(
        *("-C", repository, "merge-base", "--is-ancestor", commit, "master"),
        check=False,
    )
    if result.returncode not in (0, 1):
        result.check_returncode()
    return result.returncode == 0


def compare(repository, revision, ignored, now):
    """Return the title and text of the notification, or None and the reason."""
    commit = revision["commit"]
    if not contains(repository, commit):
        # Without the commit there is nothing to count from, only its date.
        newer = [
            timestamp
            for timestamp, _ in mainline(repository, "master", ignored)
            if timestamp > revision["date"]
        ]
        if not newer or now - min(newer) <= DAY:
            return None, f"{commit} is not in master, and master has no newer commit older than a day."
        text = f"Коммита {commit[:7]} нет в master, отставание неизвестно."
        return "Сборка не из master", f"{text}\n{UPGRADE}"

    missing = f"{commit}..master"
    every = mainline(repository, missing)
    if not every:
        return None, "The installed configuration is up to date."
    relevant = mainline(repository, missing, ignored)
    if not relevant:
        return None, "The missing commits do not change this machine."
    age = now - every[-1][0]
    if age <= DAY:
        return None, "The installed configuration is less than a day behind."

    count = int(git("-C", repository, "rev-list", "--count", missing).stdout)
    commits = plural(count, "коммит", "коммита", "коммитов")
    days = plural(int(age / DAY), "день", "дня", "дней")
    lines = [f"Отставание: {commits}, {days}", UPGRADE]
    if revision["dirty"]:
        lines.append("Собрано с незакоммиченными правками.")
    # The card in Quickshell has four lines.
    for _, title in relevant[: 1 if revision["dirty"] else 2]:
        lines.append("• " + textwrap.shorten(title, 60, placeholder="…"))
    return "Есть обновление", "\n".join(lines)


def send(title, text):
    # The previous notification would otherwise keep a second button. SIGINT makes
    # notify-send close it.
    stop = ["systemctl", "--user", "stop", f"{UNIT}.service"]
    subprocess.run(stop, stderr=subprocess.DEVNULL)
    command = ["systemd-run", "--user", "--quiet", "--collect", f"--unit={UNIT}"]
    command += ["--property=KillSignal=SIGINT", f"--setenv=PATH={os.environ['PATH']}"]
    command += [sys.executable, os.path.abspath(__file__), "show", title, text]
    subprocess.run(command, check=True)


def check(args):
    installed = xdg("XDG_DATA_HOME", ".local/share") / "dotfiles/revision.json"
    revision = json.loads(installed.read_text())
    if not revision["commit"]:
        print("The installed configuration was not built from a Git commit.")
        return

    stamp = xdg("XDG_STATE_HOME", ".local/state") / "dotfiles/outdated-notified"
    today = datetime.date.today().isoformat()
    if stamp.exists() and stamp.read_text().strip() == today:
        print("Already notified today.")
        return

    # Without Quickshell the notification would be lost, so do not ask GitHub yet.
    wait = ["gdbus", "wait", "--session", "--timeout=60"]
    subprocess.run([*wait, "org.freedesktop.Notifications"], check=True)

    repository = xdg("XDG_CACHE_HOME", ".cache") / "dotfiles/master.git"
    fetch(repository, args.url)
    title, text = compare(repository, revision, args.ignore, time.time())
    print(text)
    if title:
        send(title, text)
        stamp.parent.mkdir(parents=True, exist_ok=True)
        stamp.write_text(today + "\n")


def show(args):
    command = ["notify-send", "--app-name=Dotfiles", "--action=default=Обновить"]
    try:
        clicked = subprocess.run(
            [*command, "--", args.title, args.text],
            check=True,
            stdout=subprocess.PIPE,
            text=True,
        ).stdout.strip()
    except KeyboardInterrupt:
        return
    if clicked == "default":
        # Its own unit, so the next notification does not stop a running update.
        terminal = ["systemd-run", "--user", "--quiet", "--collect"]
        terminal += [f"--setenv=PATH={os.environ['PATH']}", "foot", "--hold"]
        directory = Path.home() / "dotfiles"
        subprocess.run([*terminal, "make", "-C", directory, "upgrade"], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    checker = commands.add_parser("check")
    checker.add_argument("--url", default=URL)
    checker.add_argument("--ignore", action="append", default=[])
    shower = commands.add_parser("show")
    shower.add_argument("title")
    shower.add_argument("text")
    args = parser.parse_args()
    try:
        check(args) if args.command == "check" else show(args)
    except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
        print(f"No comparison with master: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
