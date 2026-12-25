"""Check that the Blood media-spectrum prints the same levels as the Python fallback."""

import math
import os
from pathlib import Path
import random
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).parents[1] / "configs/quickshell/.config/quickshell/scripts/media-spectrum.py"
PROGRAM = shutil.which("media-spectrum")
RATE = 16000


def signal():
    """Ten seconds of a beat, a gliding tone and noise, with two seconds of silence."""
    noise = random.Random(1)
    data = bytearray()
    for i in range(RATE * 10):
        t = i / RATE
        beat = max(0, 1 - 4 * (t % 0.5)) * 9000 * math.sin(2 * math.pi * 90 * t)
        tone = 3000 * math.sin(2 * math.pi * (300 + 200 * math.sin(t)) * t)
        sample = 0 if 4 < t < 6 else int(beat + tone + noise.gauss(0, 900) * (int(t) % 3))
        data += sample.to_bytes(2, "little", signed=True)
    return bytes(data)


@unittest.skipUnless(PROGRAM, "media-spectrum is not in PATH")
class MediaSpectrumTest(unittest.TestCase):
    def test_programs_print_the_same_levels(self):
        with tempfile.TemporaryDirectory() as directory:
            recording = Path(directory) / "signal.raw"
            recording.write_bytes(signal())
            parec = Path(directory) / "parec"
            parec.write_text(f"#!{shutil.which('sh')}\nexec cat '{recording}'\n")
            parec.chmod(0o755)
            env = {**os.environ, "PATH": f"{directory}:{os.environ['PATH']}"}
            python, blood = (
                subprocess.run(command, env=env, stdout=subprocess.PIPE, text=True, check=True, timeout=30).stdout
                for command in ([sys.executable, "-B", str(SCRIPT)], [PROGRAM])
            )
        self.assertEqual(len(python.splitlines()), RATE * 10 // 512 - 1)
        self.assertEqual(python, blood)


if __name__ == "__main__":
    unittest.main()
