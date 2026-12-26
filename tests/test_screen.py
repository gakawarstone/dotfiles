import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/screen"


class ScreenTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        (self.home / "Images").mkdir()
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.bash = shutil.which("bash")
        self.assertIsNotNone(self.bash, "Bash is required")
        self.env = dict(os.environ, HOME=str(self.home), XDG_SESSION_TYPE="wayland",
                        PATH=f"{self.bin}:{os.environ['PATH']}", TEST_HOME=str(self.home))
        self.command("slurp", 'printf "10,20 100x80\\n"')
        self.command("grim", 'printf "%s\\n" "$*" > "$TEST_HOME/grim-args"; printf new > "${@: -1}"')
        self.command("wl-copy", 'cat > "$TEST_HOME/clipboard"')
        # The fake picker is ready as soon as it publishes its PID. Let it
        # keep running until the screenshot script stops it.
        sleep = shutil.which("sleep")
        self.command("hyprpicker", f'echo $$ > "$TEST_HOME/freeze-pid"; exec "{sleep}" 30')
        self.command("sleep", f'''
            for attempt in {{1..100}}; do
                [[ -s "$TEST_HOME/freeze-pid" ]] && exit 0
                "{sleep}" 0.01
            done
            exit 1
        ''')

    def command(self, name, body):
        path = self.bin / name
        path.write_text(f"#!{self.bash}\n{body}\n")
        path.chmod(0o755)

    def run_screen(self, mode):
        (self.home / "freeze-pid").unlink(missing_ok=True)
        return subprocess.run([self.bash, str(SCRIPT), mode], env=self.env,
                              capture_output=True, text=True)

    def test_success_copies_new_screenshot(self):
        result = self.run_screen("area")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "clipboard").read_text(), "new")
        self.assertIn("-g 11,21 98x78", (self.home / "grim-args").read_text())

    def test_monitor_captures_only_the_focused_monitor(self):
        self.command("hyprctl", """echo '[{"name":"DP-1","focused":false},{"name":"HDMI-A-1","focused":true}]'""")
        result = self.run_screen("monitor")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "clipboard").read_text(), "new")
        self.assertIn("-o HDMI-A-1 ", (self.home / "grim-args").read_text())
        self.assertFalse((self.home / "freeze-pid").exists())

    def test_monitor_fails_without_a_focused_monitor(self):
        for body in ("echo '[]'", "exit 1"):
            self.command("hyprctl", body)
            self.assertNotEqual(self.run_screen("monitor").returncode, 0)
            self.assertFalse((self.home / "grim-args").exists())
            self.assertFalse((self.home / "clipboard").exists())

    def assert_unfrozen(self):
        pid = int((self.home / "freeze-pid").read_text())
        with self.assertRaises(ProcessLookupError):
            os.kill(pid, 0)

    def test_area_is_selected_and_captured_while_frozen(self):
        frozen = 'kill -0 "$(cat "$TEST_HOME/freeze-pid")" || exit 1; '
        self.command("slurp", frozen + 'printf "10,20 100x80\\n"')
        self.command("grim", frozen + 'printf new > "${@: -1}"')
        result = self.run_screen("area")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_unfrozen()

    def test_cancellation_and_capture_failure_unfreeze_screen(self):
        self.command("grim", "exit 1")
        self.assertNotEqual(self.run_screen("area").returncode, 0)
        self.assert_unfrozen()
        self.command("slurp", "exit 1")
        self.assertNotEqual(self.run_screen("area").returncode, 0)
        self.assert_unfrozen()

    def test_cancellation_and_capture_failure_do_not_copy_old_screenshot(self):
        (self.home / "Images/screenshot.png").write_text("old")
        self.command("slurp", "exit 1")
        self.assertNotEqual(self.run_screen("area").returncode, 0)
        self.assertFalse((self.home / "clipboard").exists())
        self.command("grim", "exit 1")
        self.assertNotEqual(self.run_screen("root").returncode, 0)
        self.assertFalse((self.home / "clipboard").exists())

    def test_x11_failure_does_not_copy_old_screenshot(self):
        self.env.update(XDG_SESSION_TYPE="x11", WAYLAND_DISPLAY="")
        self.command("xwd", "exit 1")
        self.command("xclip", 'cat > "$TEST_HOME/clipboard"')
        (self.home / "Images/screenshot.jpg").write_text("old")
        self.assertNotEqual(self.run_screen("root").returncode, 0)
        self.assertFalse((self.home / "clipboard").exists())

    def test_x11_success_copies_new_screenshot(self):
        self.env.update(XDG_SESSION_TYPE="x11", WAYLAND_DISPLAY="")
        self.command("xwd", 'printf source > "${@: -1}"')
        self.command("convert", 'printf new > "$2"')
        self.command("xclip", 'cat > "$TEST_HOME/clipboard"')
        result = self.run_screen("root")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "clipboard").read_text(), "new")

    def test_invalid_mode_fails(self):
        self.assertNotEqual(self.run_screen("other").returncode, 0)
        self.assertFalse((self.home / "clipboard").exists())


if __name__ == "__main__":
    unittest.main()
