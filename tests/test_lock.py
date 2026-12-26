from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/lock"
SYSTEM_SWAYLOCK = "swaylock=/usr/bin/swaylock\n"


class LockTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.calls = self.home / "calls"
        self.theme = self.home / ".local/state/dotfiles-theme/latte/swaylock.conf"
        self.theme.parent.mkdir(parents=True)
        self.theme.write_text("color=eff1f5\n")
        (self.theme.parents[1] / "current").symlink_to("latte")
        self.config = str(self.theme.parents[1] / "current/swaylock.conf")

        for tool in ("bash", "cat", "flock", "sleep"):
            (self.bin / tool).symlink_to(shutil.which(tool))
        self.command("pgrep", f'[ -e "{self.home}/locked" ]')
        self.swaylock()

        # Never run the real locker: these tests also run inside a desktop session.
        source = SCRIPT.read_text()
        self.assertIn(SYSTEM_SWAYLOCK, source)
        self.script = self.home / "lock"
        self.script.write_text(source.replace(SYSTEM_SWAYLOCK, "swaylock=/nonexistent\n"))
        self.env = {"HOME": str(self.home), "PATH": str(self.bin),
                    "XDG_RUNTIME_DIR": str(self.home)}

    def command(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def swaylock(self, before=""):
        self.command("swaylock", f'echo "$*" >> "{self.calls}"\n{before}\n'
                                 f': > "{self.home}/locked"')

    def start(self):
        return subprocess.Popen(["bash", str(self.script)], env=self.env)

    def test_uses_the_current_theme(self):
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(self.calls.read_text(), f"--daemonize --config {self.config}\n")

    def test_parallel_calls_start_one_locker_and_return_when_locked(self):
        # Only this case needs other callers to arrive while the locker starts.
        self.swaylock("sleep 0.2")
        processes = [self.start() for _ in range(4)]
        for process in processes:
            self.assertEqual(process.wait(10), 0)
            self.assertTrue((self.home / "locked").exists())
        self.assertEqual(len(self.calls.read_text().splitlines()), 1)

    def test_locks_without_a_theme(self):
        self.theme.unlink()
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(self.calls.read_text(), "--daemonize --config /dev/null --color 1e1e2e\n")

    def test_locks_when_swaylock_rejects_the_theme(self):
        self.swaylock('case "$*" in *latte*|*current*) exit 1 ;; esac')
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(len(self.calls.read_text().splitlines()), 2)
        self.assertTrue((self.home / "locked").exists())

    def test_the_locker_does_not_hold_the_guard(self):
        self.swaylock("sleep 8 >/dev/null 2>&1 &")
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(self.start().wait(4), 0)


if __name__ == "__main__":
    unittest.main()
