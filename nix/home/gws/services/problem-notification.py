"""Notify about failed services, worn or broken disks and little free space.

`failed` runs when a unit fails, `check` every hour and after login. Both first
write the problem to the state file, so it survives until a desktop can show it.
`show` runs in its own unit, because it waits for a click on the notification.
"""

import argparse
import contextlib
import datetime
import fcntl
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

UDISKS = "org.freedesktop.UDisks2"
# "Stopping ...", which systemd logs only when something asked the unit to stop.
STOPPING = "de5b426a63be47a7b6ac3eaac82e2f6f"
MINIMUM_FREE = 10
FILESYSTEMS = set("bcachefs btrfs exfat ext2 ext3 ext4 f2fs ntfs ntfs3 vfat xfs".split())
# UDisks2 reads the disks every ten minutes. Older values say nothing about today.
FRESH = 60 * 60
# The rated endurance ends at 100 %. 80 % leaves months to buy a new disk.
WEAR = (80, 90, 100)
WEAR_ATTRIBUTES = {
    "endurance-remaining",
    "media-wearout-indicator",
    "ssd-life-left",
    "wear-leveling-count",
}
CRITICAL_WARNINGS = {
    "spare": "заканчиваются резервные ячейки",
    "temperature": "опасная температура",
    "degraded": "надёжность снижена из-за ошибок",
    "readonly": "диск перешёл в режим только для чтения",
    "volatile_mem": "не работает защита кэша при отключении питания",
    "pmr_readonly": "постоянная память доступна только для чтения",
}


def state_directory():
    base = os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state"
    return Path(base) / "dotfiles"


def today():
    return datetime.date.today().isoformat()


@contextlib.contextmanager
def locked_state():
    """Yield the state and write it back, also when a later step fails."""
    directory = state_directory()
    directory.mkdir(parents=True, exist_ok=True)
    path = directory / "problems.json"
    with open(directory / "problems.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            state = json.loads(path.read_text())
        except FileNotFoundError:
            state = {}
        except ValueError:
            print("The state file is damaged, starting again.", file=sys.stderr)
            state = {}
        state.setdefault("problems", {})
        state.setdefault("disks", {})
        try:
            yield state
        finally:
            temporary = path.with_suffix(".tmp")
            temporary.write_text(json.dumps(state, ensure_ascii=False, indent=1))
            temporary.replace(path)


def queue(state, key, title, text, unit=""):
    entry = state["problems"].setdefault(key, {})
    entry.update(title=title, text=text, unit=unit, pending=True)


def notified_today(state, key):
    return state["problems"].get(key, {}).get("notified") == today()


# Services


def stopped_on_purpose(unit):
    """A program may end with an error when it is told to stop."""
    invocation = os.environ.get("MONITOR_INVOCATION_ID")
    if not invocation:
        return False
    command = ["journalctl", "--user", "--quiet", "--output=cat", "--lines=1"]
    command += [f"MESSAGE_ID={STOPPING}", f"USER_UNIT={unit}"]
    result = subprocess.run(
        [*command, f"USER_INVOCATION_ID={invocation}"],
        stdout=subprocess.PIPE,
        text=True,
        timeout=60,
    )
    return bool(result.stdout.strip())


def failed(args):
    unit = args.unit
    if stopped_on_purpose(unit):
        print(f"{unit} was stopped on purpose.")
        return
    description = subprocess.run(
        ["systemctl", "--user", "show", "--property=Description", "--value", unit],
        stdout=subprocess.PIPE,
        text=True,
        timeout=60,
    ).stdout.strip()
    result = os.environ.get("MONITOR_SERVICE_RESULT", "")
    key = f"unit:{unit}"
    with locked_state() as state:
        if notified_today(state, key):
            print(f"Already notified about {unit} today.")
            return
        name = unit.removesuffix(".service")
        text = "\n".join(filter(None, [description, result and f"Причина: {result}"]))
        queue(state, key, f"Сбой: {name}", text, unit)
    deliver(wait=10)


# Free space


def filesystems(mountinfo):
    """Return the mount point of each writable filesystem on a local disk."""
    mounts = {}
    for line in mountinfo.splitlines():
        mount, _, source = line.partition(" - ")
        kind, device, options = source.split(" ", 2)
        fields = mount.split(" ")
        path = re.sub(r"\\([0-7]{3})", lambda m: chr(int(m[1], 8)), fields[4])
        read_only = "ro" in fields[5].split(",") or "ro" in options.split(",")
        if kind not in FILESYSTEMS or not device.startswith("/dev/") or read_only:
            continue
        # Images and USB sticks may be full on purpose.
        if device.startswith("/dev/loop") or path.startswith(("/run/media/", "/media/")):
            continue
        # Bind mounts and subvolumes share the space of one device.
        if device not in mounts or len(path) < len(mounts[device]):
            mounts[device] = path
    return sorted(mounts.values())


def size(value):
    for unit in ("Б", "КБ", "МБ", "ГБ"):
        if value < 1000:
            return f"{value:.0f} {unit}"
        value /= 1000
    return f"{value:.1f} ТБ".replace(".", ",")


def check_space(state, mountinfo):
    low = set()
    for path in filesystems(mountinfo):
        try:
            usage = os.statvfs(path)
        except OSError as error:
            print(f"Cannot read the free space of {path}: {error.strerror}", file=sys.stderr)
            continue
        # The same share as in df, without the blocks reserved for root.
        total = usage.f_blocks - usage.f_bfree + usage.f_bavail
        if not total or usage.f_bavail * 100 >= total * MINIMUM_FREE:
            continue
        key = f"space:{path}"
        low.add(key)
        if notified_today(state, key):
            continue
        free = usage.f_bavail * usage.f_frsize
        percent = usage.f_bavail * 100 // total
        text = f"Свободно {size(free)} из {size(total * usage.f_frsize)} ({percent} %)"
        print(f"{path}: {percent} % free")
        queue(state, key, f"Мало места на {path}", text)
    for key, entry in state["problems"].items():
        if key.startswith("space:") and key not in low:
            entry["pending"] = False


# Disks


def busctl(*args):
    """Call UDisks2. It never asks for a password and only reads cached values."""
    command = ["busctl", "--system", "--json=short", "--timeout=30"]
    command += ["--allow-interactive-authorization=no", "call", UDISKS]
    result = subprocess.run([*command, *args], capture_output=True, text=True, timeout=60)
    if result.returncode:
        # The message could contain the object path with the serial number.
        missing = "not provided" in result.stderr or "not found" in result.stderr
        raise LookupError("UDisks2 is not installed" if missing else "UDisks2 did not answer")
    return json.loads(result.stdout)["data"][0]


def read_drives():
    objects = busctl(
        "/org/freedesktop/UDisks2", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"
    )
    for path, interfaces in objects.items():
        drive = interfaces.get(f"{UDISKS}.Drive")
        for kind in ("NVMe.Controller", "Drive.Ata"):
            interface = f"{UDISKS}.{kind}"
            if drive and interface in interfaces:
                values = {
                    name: value["data"]
                    for name, value in {**drive, **interfaces[interface]}.items()
                }
                yield path, interface, values


def reached(value, steps):
    return sum(value >= step for step in steps)


def nvme_health(drive, attributes):
    smart = {name: value["data"] for name, value in attributes.items()}
    celsius = drive["SmartTemperature"] - 273
    # The limit of the manufacturer, 82 °C for the Samsung 990 PRO.
    limit = smart["wctemp"] - 273 if smart.get("wctemp") else 80
    spare, threshold = smart["avail_spare"], smart["spare_thresh"]
    used = smart["percent_used"]
    levels = {
        "wear": (reached(used, WEAR), f"износ {used} %"),
        # Half of the reserve is gone long before the disk itself warns.
        "spare": (
            (spare < 50) + (spare <= threshold),
            f"осталось резервных ячеек: {spare} %",
        ),
        "temperature": (int(celsius >= limit), f"температура {celsius} °C"),
    }
    for warning in drive["SmartCriticalWarning"]:
        levels[f"critical-{warning}"] = (1, CRITICAL_WARNINGS.get(warning, warning))
    counters = {
        "media_errors": (smart["media_errors"], "ошибок чтения и записи"),
        "overheated": (
            smart.get("warning_temp_time", 0) + smart.get("critical_temp_time", 0),
            "минут перегрева",
        ),
        "unsafe_shutdowns": (smart["unsafe_shutdowns"], ""),
    }
    return levels, counters


def ata_health(drive, attributes):
    # id, name, flags, value, worst, threshold, raw value, unit, options
    normalized = {row[1]: row[3] for row in attributes}
    raw = {row[1]: row[6] for row in attributes}
    celsius = round(drive["SmartTemperature"] - 273.15)
    # Common operating limits: 70 °C for an SSD, 60 °C for a hard disk.
    limit = 60 if drive["RotationRate"] else 70
    remaining = [normalized[name] for name in WEAR_ATTRIBUTES & normalized.keys()]
    # Without a known value UDisks2 gives -1.
    used = 100 - min([value for value in remaining if value >= 0], default=100)
    levels = {
        "wear": (reached(used, WEAR), f"износ {used} %"),
        "temperature": (int(celsius >= limit), f"температура {celsius} °C"),
        "failing": (int(drive["SmartFailing"]), "диск сообщает о скором отказе"),
        "attributes": (
            max(0, drive["SmartNumAttributesFailing"]),
            "показатели SMART ниже допустимых",
        ),
    }
    counters = {
        "bad_sectors": (max(0, drive["SmartNumBadSectors"]), "повреждённых секторов"),
        "uncorrectable": (
            max(0, raw.get("offline-uncorrectable", 0), raw.get("reported-uncorrect", 0)),
            "неисправимых ошибок",
        ),
    }
    return levels, counters


def compare(model, known, levels, counters):
    """Return what got worse since the last check and remember the new values."""
    lines = []
    old_levels, old_counters = known.get("levels", {}), known.get("counters", {})
    for name, (level, text) in levels.items():
        if level > old_levels.get(name, 0):
            lines.append(text)
    for name, (value, text) in counters.items():
        # Errors on a new disk matter, its history of heat and power cuts does not.
        first = 0 if name not in ("overheated", "unsafe_shutdowns") else value
        growth = value - old_counters.get(name, first)
        if growth <= 0:
            continue
        if name == "unsafe_shutdowns":
            # A power cut or the reset button, not a fault of the disk.
            print(f"{model}: {growth} more unsafe shutdowns")
        else:
            lines.append(f"{text}: {value} (+{growth})")
    known["levels"] = {name: level for name, (level, _) in levels.items() if level}
    known["counters"] = {name: value for name, (value, _) in counters.items()}
    return lines


def check_disks(state, ignored, now):
    for path, interface, drive in read_drives():
        model = drive["Model"]
        if model in ignored:
            continue
        # The path contains the serial number.
        identity = hashlib.sha256(path.encode()).hexdigest()[:12]
        known = state["disks"].setdefault(identity, {"model": model})
        if known.get("checked") == today():
            continue
        if interface.endswith("Ata") and not drive["SmartEnabled"]:
            print(f"{model}: SMART is not available")
            continue
        if now - drive["SmartUpdated"] > FRESH:
            print(f"{model}: UDisks2 has no recent values, trying again in an hour")
            continue
        attributes = busctl(path, interface, "SmartGetAttributes", "a{sv}", "0")
        health = ata_health if interface.endswith("Ata") else nvme_health
        lines = compare(model, known, *health(drive, attributes))
        known["checked"] = today()
        print(f"{model}: {'; '.join(lines) or 'no new problems'}")
        if lines:
            key = f"disk:{identity}"
            old = state["problems"].get(key, {})
            if old.get("pending"):
                lines = old["text"].split("\n") + lines
            queue(state, key, f"Проблема с диском {model}", "\n".join(lines))


def check(args):
    with locked_state() as state:
        check_space(state, args.mountinfo.read_text())
        try:
            check_disks(state, args.ignore_disk, time.time())
        except LookupError as error:
            print(f"The disks are not checked: {error}", file=sys.stderr)
    deliver(wait=60)


# Notifications


def deliver(wait):
    with locked_state() as state:
        if not any(entry["pending"] for entry in state["problems"].values()):
            return
    command = ["gdbus", "wait", "--session", f"--timeout={wait}"]
    if subprocess.run([*command, "org.freedesktop.Notifications"]).returncode:
        print("No desktop yet. The next check after login shows the problem.")
        return
    with locked_state() as state:
        for key, entry in state["problems"].items():
            if entry["pending"] and not notified_today(state, key):
                send(key, entry)
                entry.update(pending=False, notified=today())


def send(key, entry):
    # The previous notification would otherwise stay next to the new one.
    # SIGINT makes notify-send close it.
    name = f"dotfiles-problem-{hashlib.sha256(key.encode()).hexdigest()[:12]}"
    stop = ["systemctl", "--user", "stop", f"{name}.service"]
    subprocess.run(stop, stderr=subprocess.DEVNULL)
    command = ["systemd-run", "--user", "--quiet", "--collect", f"--unit={name}"]
    command += ["--property=KillSignal=SIGINT", f"--setenv=PATH={os.environ['PATH']}"]
    command += [sys.executable, os.path.abspath(__file__), "show", key]
    command += [entry["title"], entry["text"], entry["unit"]]
    subprocess.run(command, check=True)


def show(args):
    command = ["notify-send", "--app-name=Dotfiles"]
    if args.unit:
        command.append("--action=default=Журнал")
    try:
        clicked = subprocess.run(
            [*command, "--", args.title, html.escape(args.text, quote=False)],
            check=True,
            stdout=subprocess.PIPE,
            text=True,
        ).stdout.strip()
    except KeyboardInterrupt:
        return
    except subprocess.CalledProcessError:
        # Nobody saw it, so the next check tries again.
        with locked_state() as state:
            state["problems"][args.key].update(pending=True, notified="")
        raise
    if clicked == "default":
        terminal = ["systemd-run", "--user", "--quiet", "--collect"]
        terminal += [f"--setenv=PATH={os.environ['PATH']}", "foot"]
        journal = ["journalctl", "--user", "--pager-end", f"--unit={args.unit}"]
        subprocess.run([*terminal, *journal], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    failure = commands.add_parser("failed")
    failure.add_argument("unit")
    failure.set_defaults(run=failed)
    checker = commands.add_parser("check")
    checker.add_argument("--ignore-disk", action="append", default=[], metavar="MODEL")
    checker.add_argument("--mountinfo", type=Path, default=Path("/proc/self/mountinfo"))
    checker.set_defaults(run=check)
    shower = commands.add_parser("show")
    for name in ("key", "title", "text", "unit"):
        shower.add_argument(name)
    shower.set_defaults(run=show)
    args = parser.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
