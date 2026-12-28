"""Check that make upgrade updates only a clean master, then applies it."""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class UpgradeTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.origin = self.root / "origin"
        self.checkout = self.root / "checkout"
        self.env = {
            "PATH": os.environ["PATH"],
            "HOME": str(self.root),
            "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.com",
        }
        (self.origin / "scripts").mkdir(parents=True)
        (self.origin / "nix").mkdir()
        shutil.copyfile(ROOT / "Makefile", self.origin / "Makefile")
        shutil.copyfile(ROOT / "scripts/upgrade.sh", self.origin / "scripts/upgrade.sh")
        (self.origin / "nix/Makefile").write_text("switch:\n\t@echo old switch\n")
        (self.origin / ".gitignore").write_text("ignored\n")
        self.git("init", "--quiet", "--initial-branch=master")
        self.commit(self.origin, "base")
        self.git("clone", "--quiet", self.origin, self.checkout)
        (self.origin / "nix/Makefile").write_text("switch:\n\t@echo new switch\n")
        self.commit(self.origin, "newer")

    def git(self, *args, cwd=None):
        command = ["git", *map(str, args)]
        return subprocess.run(
            command, cwd=cwd or self.origin, env=self.env, check=True, capture_output=True, text=True
        ).stdout.strip()

    def commit(self, directory, title):
        self.git("add", "--all", "--force", cwd=directory)
        self.git("commit", "--quiet", "--allow-empty", "-m", title, cwd=directory)

    def upgrade(self):
        return subprocess.run(
            ["make", "-C", str(self.checkout), "upgrade"],
            env=self.env,
            capture_output=True,
            text=True,
        )

    def assert_stops(self, message):
        before = self.git("rev-parse", "HEAD", cwd=self.checkout)
        status = self.git("status", "--porcelain", cwd=self.checkout)
        result = self.upgrade()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(message, result.stderr)
        self.assertNotIn("switch", result.stdout)
        self.assertEqual(self.git("rev-parse", "HEAD", cwd=self.checkout), before)
        self.assertEqual(self.git("status", "--porcelain", cwd=self.checkout), status)

    def test_fast_forwards_and_switches_to_the_new_version(self):
        result = self.upgrade()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("new switch", result.stdout)
        head = self.git("rev-parse", "HEAD", cwd=self.checkout)
        self.assertEqual(head, self.git("rev-parse", "HEAD"))
        # Without anything new it applies the checkout again.
        self.assertIn("new switch", self.upgrade().stdout)

    def test_stops_with_uncommitted_changes(self):
        (self.checkout / "new").write_text("untracked")
        self.assert_stops("uncommitted changes")
        (self.checkout / "new").unlink()
        (self.checkout / ".gitignore").write_text("edited")
        self.assert_stops("uncommitted changes")

    def test_stops_on_another_branch(self):
        self.git("switch", "--quiet", "-c", "feature", cwd=self.checkout)
        self.assert_stops("is on feature")
        self.git("switch", "--quiet", "--detach", cwd=self.checkout)
        self.assert_stops("No branch")

    def test_stops_with_commits_missing_on_github(self):
        self.commit(self.checkout, "local")
        self.assert_stops("not on GitHub")

    def test_stops_before_replacing_an_ignored_file(self):
        (self.origin / "ignored").write_text("theirs")
        self.commit(self.origin, "track it")
        (self.checkout / "ignored").write_text("mine")
        self.assert_stops("ignored")
        self.assertEqual((self.checkout / "ignored").read_text(), "mine")

    def test_stops_without_network(self):
        self.origin.rename(self.root / "moved")
        self.assert_stops("origin")


if __name__ == "__main__":
    unittest.main()
