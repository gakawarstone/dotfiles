"""Merge declared settings into a file that the application also writes."""

import json
import os
from pathlib import Path
import sys
import tempfile

import tomlkit

FORMATS = {
    ".json": (json.loads, lambda data: json.dumps(data, indent=2, ensure_ascii=False) + "\n"),
    ".toml": (tomlkit.parse, tomlkit.dumps),
}


def merge(current, declared):
    """Set the declared keys in place and report whether anything changed."""
    changed = False
    for key, value in declared.items():
        if isinstance(value, dict) and isinstance(current.get(key), dict):
            changed |= merge(current[key], value)
        elif key not in current or current[key] != value:
            current[key] = value
            changed = True
    return changed


def main(source, target):
    parse, dump = FORMATS[target.suffix]
    if target.is_symlink():
        raise ValueError("it is a symlink; replace it with a regular file first")

    text = target.read_text() if target.exists() else ""
    current = parse(text or ("{}" if target.suffix == ".json" else ""))
    if not isinstance(current, dict):
        raise ValueError("the top level is not an object")
    declared = parse(source.read_text())
    if hasattr(declared, "unwrap"):
        declared = declared.unwrap()
    if not merge(current, declared):
        return

    output = dump(current)
    parse(output)
    target.parent.mkdir(parents=True, exist_ok=True)
    handle, staged = tempfile.mkstemp(dir=target.parent, prefix=f".{target.name}.")
    try:
        with os.fdopen(handle, "w") as stream:
            stream.write(output)
        # New files keep mkstemp's 0600 mode.
        if target.exists():
            os.chmod(staged, target.stat().st_mode & 0o777)
        os.replace(staged, target)
    except BaseException:
        os.unlink(staged)
        raise


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError) as error:
        sys.exit(f"Shared settings: left {sys.argv[2]} unchanged: {error}")
