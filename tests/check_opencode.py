#!/usr/bin/env python3
"""Test current OpenCode configuration without personal data or network calls."""

import json
import os
from pathlib import Path
import subprocess
import tempfile


config = Path.home() / ".config/opencode"
data = json.loads((config / "opencode.json").read_text())
assert "strict" in data.get("agents", {})
with tempfile.TemporaryDirectory(prefix="opencode-check-") as tmp:
    root = Path(tmp)
    binary = root / "bin"
    binary.mkdir()
    wakatime = binary / "wakatime-cli"
    wakatime.write_text("#!/bin/sh\nexit 0\n")
    wakatime.chmod(0o755)
    env = dict(os.environ, HOME=tmp, WAKATIME_HOME=str(root / "wakatime"),
               PATH=f'{binary}:{os.environ.get("PATH", "")}')
    subprocess.run(["node", str(Path(__file__).with_suffix(".mjs")), str(config)],
                   env=env, cwd=root, timeout=15, check=True)
