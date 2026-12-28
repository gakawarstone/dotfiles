import json
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "nix/home/gws/services/outdated-notification.py"
)
DAY = 24 * 60 * 60


class OutdatedNotificationTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.log = self.root / "calls"
        self.log.touch()
        (self.root / "bin").mkdir()
        for name in ("gdbus", "systemctl", "systemd-run"):
            self.command(name)
        self.env = {
            "PATH": f"{self.root}/bin:{os.environ['PATH']}",
            "HOME": str(self.root / "home"),
            "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.com",
        }
        self.origin = self.root / "origin"
        self.git("init", "--quiet", "--initial-branch=master", self.origin, cwd="/")
        self.git("config", "uploadpack.allowFilter", "true")
        self.base = self.commit("base", 30)

    def command(self, name, code=0, output=""):
        path = self.root / "bin" / name
        path.write_text(
            f"#!{sys.executable}\nimport json, sys\n"
            f"open({str(self.log)!r}, 'a').write(json.dumps([{name!r}, *sys.argv[1:]]) + '\\n')\n"
            f"print({output!r})\nsys.exit({code})\n"
        )
        path.chmod(0o755)

    def calls(self, name):
        calls = map(json.loads, self.log.read_text().splitlines())
        return [call[1:] for call in calls if call[0] == name]

    def git(self, *args, days=0, cwd=None):
        date = f"{int(time.time() - days * DAY - 60)} +0000"
        return subprocess.run(
            ["git", *map(str, args)],
            cwd=cwd or self.origin,
            env={**self.env, "GIT_AUTHOR_DATE": date, "GIT_COMMITTER_DATE": date},
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()

    def commit(self, title, days, path="flake.nix"):
        file = self.origin / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(title)
        self.git("add", path)
        self.git("commit", "--quiet", "-m", title, days=days)
        return self.git("rev-parse", "HEAD")

    def install(self, commit, dirty=False, days=30):
        path = self.root / "home/.local/share/dotfiles/revision.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        date = int(time.time() - days * DAY)
        path.write_text(json.dumps({"commit": commit, "dirty": dirty, "date": date}))

    def check(self, *args, url=None, code=0):
        result = subprocess.run(
            [sys.executable, str(SCRIPT), "check", "--url", url or f"file://{self.origin}", *args],
            env=self.env,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, code, result.stderr)
        self.output = result.stdout + result.stderr
        # The last two arguments are the title and the text.
        return [tuple(call[-2:]) for call in self.calls("systemd-run")]

    def test_up_to_date_or_recent_changes_stay_quiet(self):
        self.install(self.base)
        self.assertEqual(self.check(), [])
        self.assertIn("up to date", self.output)
        self.commit("new", 0.9)
        self.assertEqual(self.check(), [])
        self.assertIn("less than a day", self.output)

    def test_counts_from_the_oldest_missing_commit(self):
        self.install(self.base)
        self.commit("feat: first", 3.5)
        self.commit("feat: second", 2)
        self.commit("feat: third", 0)
        ((title, text),) = self.check()
        self.assertEqual(title, "Есть обновление")
        self.assertEqual(
            text.split("\n"),
            [
                "Отставание: 3 коммита, 3 дня",
                "make -C ~/dotfiles upgrade",
                "• feat: third",
                "• feat: second",
            ],
        )

    def test_merge_counts_from_when_it_reached_master(self):
        self.install(self.base)
        self.git("switch", "--quiet", "-c", "branch")
        self.commit("old work", 20)
        self.git("switch", "--quiet", "master")
        merge = ("merge", "--quiet", "--no-ff", "-m", "Merge pull request #1 from a/b")
        self.git(*merge, "-m", "feat: from a branch", "branch", days=0.5)
        self.assertEqual(self.check(), [])
        self.commit("later", 0)
        self.assertEqual(self.check(), [])

    def test_merge_shows_the_title_of_the_pull_request(self):
        self.install(self.base)
        self.git("switch", "--quiet", "-c", "branch")
        self.commit("old work", 20)
        self.git("switch", "--quiet", "master")
        merge = ("merge", "--quiet", "--no-ff", "-m", "Merge pull request #1 from a/b")
        self.git(*merge, "-m", "feat: from a branch", "branch", days=1.5)
        ((_, text),) = self.check()
        self.assertIn("2 коммита, 1 день", text)
        self.assertIn("• feat: from a branch", text)
        self.assertNotIn("Merge pull request", text)

    def test_build_from_a_branch_merged_later(self):
        self.git("switch", "--quiet", "-c", "branch")
        self.install(self.commit("work", 6, "work"))
        self.git("switch", "--quiet", "master")
        self.commit("meanwhile", 5)
        self.git("merge", "--quiet", "--no-ff", "-m", "merge", "branch", days=4)
        ((_, text),) = self.check()
        self.assertIn("2 коммита, 5 дней", text)

    def test_ignored_paths(self):
        self.install(self.base)
        ignore = ("--ignore=docs/**", "--ignore=**/README.md", "--ignore=nix/**/arch-*.nix")
        self.commit("docs: guide", 5, "docs/deep/guide.md")
        self.commit("docs: readme", 5, "README.md")
        self.commit("docs: nested readme", 5, "configs/app/README.md")
        self.commit("feat: other machine", 5, "nix/home/apps/arch-zen.nix")
        self.assertEqual(self.check(*ignore), [])
        self.assertIn("do not change this machine", self.output)
        self.commit("feat: skill", 2, "configs/agents/SKILL.md")
        ((_, text),) = self.check(*ignore)
        self.assertIn("5 коммитов, 5 дней", text)
        self.assertIn("feat: skill", text)
        self.assertNotIn("docs:", text)

    def test_dirty_build_is_named(self):
        self.install(self.base, dirty=True)
        self.commit("new", 2)
        ((_, text),) = self.check()
        self.assertIn("1 коммит, 2 дня", text)
        self.assertIn("незакоммиченными", text)

    def test_commit_outside_master_gives_no_number(self):
        self.git("switch", "--quiet", "-c", "branch")
        commit = self.commit("work", 3)
        self.git("switch", "--quiet", "master")
        self.install(commit, days=3)
        self.commit("new", 0.5)
        self.assertEqual(self.check(), [])
        self.commit("older", 2)
        ((title, text),) = self.check()
        self.assertEqual(title, "Сборка не из master")
        self.assertIn(f"Коммита {commit[:7]} нет в master", text)
        self.assertNotIn("Отставание:", text)

    def test_notifies_once_a_day(self):
        self.install(self.base)
        self.commit("new", 2)
        self.assertEqual(len(self.check()), 1)
        # Not even GitHub is asked again.
        self.assertEqual(len(self.check(url="file:///missing")), 1)
        stamp = self.root / "home/.local/state/dotfiles/outdated-notified"
        stamp.write_text("2000-01-01\n")
        self.assertEqual(len(self.check()), 2)

    def test_unreachable_master_fails_without_notification(self):
        self.install(self.base)
        self.commit("new", 2)
        self.assertEqual(self.check(url="file:///missing", code=1), [])
        self.assertIn("No comparison with master", self.output)
        # The next attempt starts from scratch, and a later failure keeps the clone.
        self.assertEqual(len(self.check()), 1)
        (self.root / "home/.local/state/dotfiles/outdated-notified").unlink()
        self.origin.rename(self.root / "moved")
        self.assertEqual(len(self.check(code=1)), 1)

    def test_waits_for_the_notification_server_before_the_network(self):
        self.install(self.base)
        self.commit("new", 2)
        self.command("gdbus", code=1)
        self.assertEqual(self.check(code=1), [])
        self.assertFalse((self.root / "home/.cache").exists())

    def test_failed_notification_is_tried_again(self):
        self.install(self.base)
        self.commit("new", 2)
        self.command("systemd-run", code=1)
        self.check(code=1)
        self.command("systemd-run")
        self.assertEqual(len(self.check()), 2)

    def test_build_without_git_is_skipped(self):
        self.install("")
        self.assertEqual(self.check(url="file:///missing"), [])
        self.assertIn("not built from a Git commit", self.output)

    def show(self):
        command = [sys.executable, str(SCRIPT), "show", "title", "text"]
        subprocess.run(command, env=self.env, check=True)
        return self.calls("systemd-run")

    def test_click_opens_the_update_in_a_terminal(self):
        self.command("notify-send", output="default")
        (call,) = self.show()
        directory = str(self.root / "home/dotfiles")
        self.assertEqual(call[-6:], ["foot", "--hold", "make", "-C", directory, "upgrade"])

    def test_closed_notification_does_nothing(self):
        self.command("notify-send")
        self.assertEqual(self.show(), [])


if __name__ == "__main__":
    unittest.main()
