#!/usr/bin/env python3
"""Run the auto-update launcher with fake releases, Nix builds and programs."""
import os
import pty
import shlex
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

LAUNCHER = Path(__file__).resolve().parents[1] / "nix/packages/auto-update/launch.sh"
BASH = shutil.which("bash")
SHA256 = "a" * 64

FAKE_NIX = """
echo "$*" >> "$ROOT/nix.log"
# Ctrl-C while touch exits would be lost, so the shell creates the file itself.
[[ ! -e $ROOT/slow ]] || { : > "$ROOT/building"; sleep 30; }
[[ ! -e $ROOT/broken ]] || exit 1
while (($#)); do
  case $1 in
    version) version=$2 ;;
    --out-link) link=$2 ;;
  esac
  shift
done
ln -sfn "$(bash "$ROOT/make-package" "$version")" "$link"
"""

# A package whose program prints its version, arguments and PATH.
MAKE_PACKAGE = """
package=$ROOT/store/hash-agent-cli-$1
mkdir -p "$package/bin"
printf '#!%s\\necho "%s [$*] $PATH"\\n' "$(command -v bash)" "$1" > "$package/bin/agent"
chmod +x "$package/bin/agent"
echo "$package"
"""


class AutoUpdateTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.state = self.root / "state/dotfiles/auto-update"
        self.env = dict(os.environ, ROOT=str(self.root), XDG_STATE_HOME=str(self.root / "state"))
        (self.root / "tools").mkdir()
        self.tool("nix", FAKE_NIX)
        self.tool("nix-store", 'echo "$*" >> "$ROOT/nix-store.log"\n')
        self.tool("notify-send", 'echo "$*" >> "$ROOT/notify.log"\n')
        self.tool("pgrep", '[[ -e $ROOT/running ]]\n')
        (self.root / "make-package").write_text(MAKE_PACKAGE)
        self.release("1.10.0")
        self.launcher(pinned="1.9.0")

    def tool(self, name, body):
        path = self.root / "tools" / name
        path.write_text(f"#!{BASH}\n{body}")
        path.chmod(0o755)

    def package(self, version):
        return subprocess.check_output(
            [BASH, self.root / "make-package", version], env=self.env, text=True).strip()

    def release(self, version):
        (self.root / "release").write_text(f"{version} {SHA256}\n")

    def launcher(self, pinned, gui="", deferred=""):
        self.agent = self.root / "agent"
        settings = {
            "app": "agent", "name": "agent-cli", "gui": gui, "deferred": deferred, "pinned": self.package(pinned),
            "recipe": "recipe.nix", "downloads": "agent-download",
            "tools": self.root / "tools", "self": self.agent,
        }
        lines = [f"{key}={shlex.quote(str(value))}" for key, value in settings.items()]
        lines.append('latest_release() { echo check >> "$ROOT/checks"; cat "$ROOT/release"; }')
        self.agent.write_text(f"#!{BASH}\n" + "\n".join(lines) + "\n" + LAUNCHER.read_text())
        self.agent.chmod(0o755)

    def log(self, name):
        path = self.root / name
        return path.read_text() if path.exists() else ""

    def start(self, *args, **env):
        """Start without a terminal, like T3 Code does."""
        return subprocess.run([self.agent, *args], env=self.env | env, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=20)

    def start_in_terminal(self, *args, interrupt=False):
        pid, terminal = pty.fork()
        if pid == 0:
            os.execve(self.agent, [str(self.agent), *args], self.env)
        if interrupt:
            self.wait_for(self.root / "building")
            os.write(terminal, b"\x03")
        output = b""
        while True:
            try:
                chunk = os.read(terminal, 4096)
            except OSError:
                break
            if not chunk:
                break
            output += chunk
        os.close(terminal)
        self.assertEqual(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), 0, output)
        return output.decode()

    def wait_for(self, path):
        deadline = time.monotonic() + 10
        while not os.path.lexists(path):
            self.assertLess(time.monotonic(), deadline, f"{path} did not appear")
            time.sleep(0.02)

    def wait_for_text(self, name, text):
        deadline = time.monotonic() + 10
        while text not in self.log(name):
            self.assertLess(time.monotonic(), deadline, f"{text!r} is not in {name}")
            time.sleep(0.02)

    def test_terminal_start_runs_the_new_release(self):
        output = self.start_in_terminal("--resume", "a b")
        self.assertIn("Updating to 1.10.0", output)
        # The program must not inherit the launcher's own tools.
        self.assertIn(f"1.10.0 [--resume a b] {self.env['PATH']}\r\n", output)
        self.assertIn(f"--argstr sha256 {SHA256}", self.log("nix.log"))

        self.start_in_terminal()
        self.assertEqual(len(self.log("nix.log").splitlines()), 1)

    def test_next_update_deletes_the_previous_one(self):
        self.start_in_terminal()
        self.assertNotIn("--delete", self.log("nix-store.log"))
        self.release("1.11.0")
        self.assertIn("1.11.0 []", self.start_in_terminal())
        self.assertIn(f"--delete {self.package('1.10.0')}", self.log("nix-store.log"))
        self.assertNotIn("1.9.0", self.log("nix-store.log"))

    def test_start_without_terminal_updates_in_the_background(self):
        result = self.start("--version")
        self.assertTrue(result.stdout.startswith("1.9.0 [--version]"), result)
        self.assertEqual(result.stderr, "")
        self.wait_for(self.state / "agent")
        self.assertTrue(self.start().stdout.startswith("1.10.0 "))
        self.assertEqual(self.log("checks").count("check"), 1)

    def test_failures_start_the_installed_version(self):
        for release in ("", "<html>", "1.10.0 short"):
            with self.subTest(release=release):
                (self.root / "release").write_text(release)
                self.assertIn("1.9.0 []", self.start_in_terminal())
        self.assertEqual(self.log("nix.log"), "")

        self.release("1.10.0")
        (self.root / "broken").touch()
        output = self.start_in_terminal()
        self.assertIn("Update failed", output)
        self.assertIn("1.9.0 []", output)

    def test_ctrl_c_skips_the_update(self):
        (self.root / "slow").touch()
        self.assertIn("1.9.0 []", self.start_in_terminal(interrupt=True))

    def test_never_downgrades(self):
        self.release("1.8.0")
        self.assertIn("1.9.0 []", self.start_in_terminal())
        self.assertEqual(self.log("nix.log"), "")

    def test_repository_version_wins_when_newer(self):
        self.start_in_terminal()
        self.launcher(pinned="1.12.0")
        self.assertIn("1.12.0 []", self.start_in_terminal())

    def test_pinned_version_on_request(self):
        self.start_in_terminal()
        self.assertTrue(self.start(DOTFILES_PINNED="1").stdout.startswith("1.9.0 "))

    def test_desktop_program_updates_before_it_starts(self):
        self.launcher(pinned="1.9.0", gui="Agent")
        self.assertTrue(self.start().stdout.startswith("1.10.0 "))
        self.assertIn("Updating to 1.10.0", self.log("notify.log"))

    def test_running_desktop_program_gets_links_without_delay(self):
        self.launcher(pinned="1.9.0", gui="Agent")
        (self.root / "running").touch()
        self.assertTrue(self.start("agent://threads/1").stdout.startswith("1.9.0 [agent://"))
        self.assertEqual(self.log("checks"), "")

    def test_deferred_program_never_waits_for_an_update(self):
        self.launcher(pinned="1.9.0", gui="Agent", deferred="1")
        self.assertIn("1.9.0 [https://example.org]", self.start_in_terminal("https://example.org"))
        self.wait_for(self.state / "agent")
        self.wait_for_text("notify.log", "1.10.0 is ready for the next start")
        self.assertTrue(self.start().stdout.startswith("1.10.0 "))

    def test_deferred_program_reports_a_failed_update(self):
        self.launcher(pinned="1.9.0", gui="Agent", deferred="1")
        (self.root / "broken").touch()
        self.assertTrue(self.start().stdout.startswith("1.9.0 "))
        self.wait_for_text("notify.log", "Update failed")


if __name__ == "__main__":
    unittest.main()
