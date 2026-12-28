import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/lock"
HYPRIDLE = os.environ.get("HYPRIDLE_CONF")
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
        path.unlink(missing_ok=True)  # A running script keeps its old file.
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)

    def swaylock(self, before=""):
        self.command("swaylock", f'echo "$*" >> "{self.calls}"\n{before}\n'
                                 f': > "{self.home}/locked"')

    def start(self):
        return subprocess.Popen(["bash", str(self.script)], env=self.env)

    def real_pgrep(self):
        # Only children of this test count, not the locker of the desktop.
        self.command("pgrep", f'exec "{shutil.which("pgrep")}" -P {os.getpid()} "$@"')

    def process(self, name, *args):
        # The kernel takes the process name from the script and cuts it.
        self.command(name, "echo; read -r _")
        process = subprocess.Popen([self.bin / name, *args],
                                   stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.addCleanup(process.communicate)
        process.stdout.readline()
        return process

    # Arch, NixOS, and two programs that only mention swaylock.
    PROCESSES = ((("swaylock",), True), ((".swaylock-wrapped",), True),
                 (("nvim", "swaylock"), False), (("swaylock-editor",), False))

    def test_recognizes_a_running_locker(self):
        self.real_pgrep()
        for command, locked in self.PROCESSES:
            with self.subTest(command=command):
                self.calls.unlink(missing_ok=True)
                process = self.process(*command)
                self.swaylock()
                self.assertEqual(self.start().wait(10), 0)
                self.assertEqual(self.calls.exists(), not locked)
                process.communicate()

    @unittest.skipUnless(HYPRIDLE, "needs HYPRIDLE_CONF, the generated file")
    def test_idle_rules_recognize_a_running_locker(self):
        self.real_pgrep()
        for name in ("hyprctl", "systemctl"):
            self.command(name, f'echo {name} >> "{self.calls}"')
        rules = re.findall(r"on-timeout=(pgrep .*)", Path(HYPRIDLE).read_text())
        self.assertEqual(len(rules), 2)
        for command, locked in self.PROCESSES:
            with self.subTest(command=command):
                self.calls.unlink(missing_ok=True)
                process = self.process(*command)
                for rule in rules:
                    subprocess.run([shutil.which("sh"), "-c", rule], env=self.env, timeout=10)
                calls = self.calls.read_text().split() if self.calls.exists() else []
                self.assertEqual(calls, ["hyprctl", "systemctl"] if locked else [])
                process.communicate()

    def test_uses_the_current_theme(self):
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(self.calls.read_text(), f"--daemonize --config {self.config}\n")

    def assert_parallel_calls(self, expected, before=""):
        self.swaylock(before + "\nsleep 0.2")
        processes = [self.start() for _ in range(4)]
        for process in processes:
            self.assertEqual(process.wait(10), 0)
            self.assertTrue((self.home / "locked").exists())
        self.assertEqual(self.calls.read_text().splitlines(), expected)

    def test_parallel_calls_start_one_locker_and_return_when_locked(self):
        self.assert_parallel_calls([f"--daemonize --config {self.config}"])

    def test_parallel_calls_without_a_theme(self):
        self.theme.unlink()
        self.assert_parallel_calls(["--daemonize --config /dev/null --color 1e1e2e"])

    def test_parallel_calls_when_swaylock_rejects_the_theme(self):
        self.assert_parallel_calls(
            [f"--daemonize --config {self.config}", "--daemonize --config /dev/null --color 1e1e2e"],
            before='[ "$3" = /dev/null ] || exit 1',
        )

    def test_fallback_failure_is_propagated(self):
        self.theme.unlink()
        self.swaylock("exit 42")
        self.assertEqual(self.start().wait(10), 42)

    def assert_guard_released(self):
        self.swaylock("sleep 8 >/dev/null 2>&1 &")
        self.assertEqual(self.start().wait(10), 0)
        self.assertEqual(self.start().wait(4), 0)

    def test_the_locker_does_not_hold_the_guard(self):
        self.assert_guard_released()

    def test_fallback_does_not_hold_the_guard(self):
        self.theme.unlink()
        self.assert_guard_released()


if __name__ == "__main__":
    unittest.main()
