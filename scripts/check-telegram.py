"""Find the PC's old Telegram entry points before switching to the Nix client."""
import argparse
from pathlib import Path
import shlex
import sys


def overrides(home):
    commands = [home / name for name in (
        ".local/bin/Telegram", ".local/bin/telegram-desktop",
        ".local/opt/Telegram/Telegram", "core/Telegram/Telegram",
    )]
    for path in commands:
        if path.is_symlink() and path.resolve().is_relative_to("/nix/store"):
            continue
        if path.is_file() or path.is_symlink():
            yield path

    for directory, pattern in (
        (".local/share/applications", "*.desktop"),
        (".config/autostart", "*.desktop"),
        (".local/share/dbus-1/services", "*.service"),
    ):
        for path in (home / directory).glob(pattern):
            if not path.is_file():
                continue
            for line in path.read_text(errors="replace").splitlines():
                key, _, value = line.partition("=")
                if key.strip() not in ("Exec", "TryExec") or "telegram" not in value.lower():
                    continue
                try:
                    args = shlex.split(value)
                except ValueError:
                    continue
                if not args:
                    continue
                executable = Path(args[0])
                generated = path.name.startswith("org.telegram.desktop._")
                if executable in commands or (
                    generated and executable.is_absolute() and executable.name == "Telegram"
                    and not executable.is_relative_to("/nix/store")
                ):
                    yield path
                    break


def check_data(home, version):
    major, minor, patch = map(int, version.split("."))
    supported = major * 1_000_000 + minor * 1000 + patch
    for name in ("key_datas", "settingss"):
        path = home / ".local/share/TelegramDesktop/tdata" / name
        if not path.exists():
            continue
        with path.open("rb") as stream:
            header = stream.read(8)
        if len(header) != 8 or header[:4] != b"TDF$":
            sys.exit(f"Cannot verify Telegram data version in {path}")
        written = int.from_bytes(header[4:], "little")
        if written > supported:
            sys.exit(f"{path} was written by {written}, newer than Telegram {version}. Update the Nix package first.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", help="check data against the Nix package before activation")
    args = parser.parse_args()
    home = Path.home()
    if args.version:
        check_data(home, args.version)
    paths = list(overrides(home))
    for path in paths:
        print(f"telegram  {path} -> manual Telegram entry (see nix/README.md)")
    return int(bool(paths))


if __name__ == "__main__":
    sys.exit(main())
