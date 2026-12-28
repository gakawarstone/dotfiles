"""The package list is well formed, and the comparison reports both directions."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/arch-packages.sh"


class ArchPackagesTests(unittest.TestCase):
    def run_script(self, command, installed=(), explicit=()):
        with tempfile.TemporaryDirectory() as tmp:
            pacman = Path(tmp) / "pacman"
            pacman.write_text("#!/bin/sh\ncase $1 in\n"
                              f"-Qq) printf '%s\\n' {' '.join(installed)} ;;\n"
                              f"-Qqe) printf '%s\\n' {' '.join(explicit)} ;;\n"
                              "*) exit 9 ;;\nesac\n")
            pacman.chmod(0o755)
            env = {**os.environ, "PATH": f"{tmp}:{os.environ['PATH']}"}
            result = subprocess.run(["bash", SCRIPT, command], env=env,
                                    capture_output=True, text=True)
        self.assertEqual(result.stderr, "")
        return result.returncode, result.stdout.splitlines()

    def setUp(self):
        self.repo = self.run_script("list")[1]
        self.aur = self.run_script("aur")[1]
        self.all = self.repo + self.aur

    def test_list(self):
        self.assertIn("linux-zen", self.repo)
        self.assertIn("yay-bin", self.aur)
        self.assertNotIn("yay-bin", self.repo)
        self.assertEqual(len(self.all), len(set(self.all)))
        for name in self.all:
            self.assertRegex(name, r"^[a-z0-9][a-z0-9@._+-]*$")

    def test_match_ignores_dependencies(self):
        # An unlisted dependency and a listed package that is only a dependency.
        code, lines = self.run_script("diff", [*self.all, "zlib"], self.all[1:])
        self.assertEqual((code, len(lines)), (0, 1))

    def test_differences(self):
        code, lines = self.run_script("diff", [*self.all[1:], "htop"], [*self.all[1:], "htop"])
        self.assertEqual(code, 1)
        self.assertEqual(lines, ["In the list, not installed:", self.all[0],
                                 "Installed, not in the list:", "htop"])


if __name__ == "__main__":
    unittest.main()
