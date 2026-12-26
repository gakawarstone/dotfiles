"""The scan reports links and programs that bypass the repository, and nothing else."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/check-overrides.sh"


class CheckOverridesTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve() / "home"
        self.checkout = self.home / "dotfiles"
        self.worktree = self.home / "other"
        self.nix = self.home / ".nix-profile/bin"
        self.bin = self.home / ".local/bin"
        for directory in (self.checkout / "scripts", self.nix, self.bin, self.home / ".config"):
            directory.mkdir(parents=True)
        shutil.copy(SCRIPT, self.checkout / "scripts")
        self.env = {**os.environ, "HOME": str(self.home), "USER": "test",
                    "GIT_CONFIG_GLOBAL": "/dev/null"}
        self.git("init", "--quiet")
        self.git("-c", "user.name=t", "-c", "user.email=t@example.invalid",
                 "commit", "--quiet", "--allow-empty", "--message", "test")
        self.git("worktree", "add", "--quiet", "--detach", str(self.worktree))

    def git(self, *args):
        subprocess.run(["git", "-C", self.checkout, *args], env=self.env, check=True)

    def program(self, path):
        path.write_text("#!/bin/sh\n")
        path.chmod(0o755)

    def scan(self):
        result = subprocess.run(["bash", self.checkout / "scripts/check-overrides.sh"],
                                env=self.env, capture_output=True, text=True)
        self.assertEqual(result.stderr, "")
        lines = [line.split() for line in result.stdout.splitlines()]
        found = {(line[0], line[1].removeprefix(f"{self.home}/")) for line in lines if "->" in line}
        self.assertEqual(result.returncode, 1 if found else 0)
        return found

    def test_clean_home(self):
        (self.home / ".config/valid").symlink_to("../dotfiles/scripts")
        (self.home / ".config/unrelated").symlink_to("missing")
        self.program(self.bin / "only-local")
        self.program(self.nix / "only-nix")
        self.assertEqual(self.scan(), set())

    def test_broken_links_and_links_into_worktrees(self):
        (self.home / ".config/old").symlink_to("../dotfiles/gone")
        (self.home / ".config/other").symlink_to(self.worktree)
        # The worktree of T3 Code is already deleted.
        (self.home / ".config/t3").symlink_to(self.home / ".t3/worktrees/dotfiles/gone/file")
        backups = self.home / ".local/state/dotfiles-backups"
        backups.mkdir(parents=True)
        (backups / "link").symlink_to(self.checkout / "gone")
        self.assertEqual(self.scan(), {("broken", ".config/old"),
                                       ("worktree", ".config/other"), ("worktree", ".config/t3")})

    def test_programs_that_hide_nix(self):
        for name in ("copy", "linked", "managed"):
            self.program(self.nix / name)
        self.program(self.bin / "copy")
        self.program(self.home / "installed")
        (self.bin / "linked").symlink_to(self.home / "installed")
        store = next(Path("/nix/store").glob("*-bash-*/bin/bash"), None)
        if store:
            (self.bin / "managed").symlink_to(store)
        self.assertEqual(self.scan(), {("hides", ".local/bin/copy"), ("hides", ".local/bin/linked")})


if __name__ == "__main__":
    unittest.main()
