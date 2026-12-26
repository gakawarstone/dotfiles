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
        self.command("slurp", 'printf "10 20 100 80 DP-1\\n"')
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
        self.assertIn("-g 10,20 100x80", (self.home / "grim-args").read_text())

    def test_click_captures_the_monitor_under_the_cursor(self):
        # slurp 1.5 cancels a click unless -o offers the monitors.
        for selection, target in (("2560 0 2560 1440", "-g 2560,0 2560x1440 "),
                                  ("2600 20 4 9", "-o HDMI-A-1 ")):
            with self.subTest(selection=selection):
                self.command("slurp", f'[[ "$1" == -o ]] && printf "{selection} HDMI-A-1\\n"')
                result = self.run_screen("area")
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn(target, (self.home / "grim-args").read_text())
                self.assertEqual((self.home / "clipboard").read_text(), "new")
                self.assert_unfrozen()

    def test_thin_selection_is_still_an_area(self):
        self.command("slurp", 'printf "10 20 100 5 DP-1\\n"')
        self.assertEqual(self.run_screen("area").returncode, 0)
        self.assertIn("-g 10,20 100x5 ", (self.home / "grim-args").read_text())

    def assert_unfrozen(self):
        pid = int((self.home / "freeze-pid").read_text())
        with self.assertRaises(ProcessLookupError):
            os.kill(pid, 0)

    def test_area_is_selected_and_captured_while_frozen(self):
        frozen = 'kill -0 "$(cat "$TEST_HOME/freeze-pid")" || exit 1; '
        self.command("slurp", frozen + 'printf "10 20 100 80 DP-1\\n"')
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

    def test_capture_creates_missing_images_directory(self):
        self.command("xwd", 'printf new > "$3"')
        self.command("import", 'printf new > "$1"')
        self.command("convert", 'cat "$1" > "$2"')
        self.command("xclip", 'cat > "$TEST_HOME/clipboard"')
        images = self.home / "Images"
        for session, extension in (("wayland", "png"), ("x11", "jpg")):
            self.env.update(XDG_SESSION_TYPE=session, WAYLAND_DISPLAY="")
            for mode in ("root", "area"):
                with self.subTest(session=session, mode=mode):
                    if images.exists():
                        shutil.rmtree(images)
                    (self.home / "clipboard").unlink(missing_ok=True)
                    result = self.run_screen(mode)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    screenshot = images / f"screenshot.{extension}"
                    self.assertEqual(screenshot.read_text(), "new")
                    self.assertEqual((self.home / "clipboard").read_text(), "new")

    def test_images_file_blocks_capture(self):
        images = self.home / "Images"
        images.rmdir()
        images.write_text("keep")
        for name in ("grim", "xwd", "convert", "wl-copy", "xclip"):
            self.command(name, 'echo called > "$TEST_HOME/called"')
        for session in ("wayland", "x11"):
            self.env.update(XDG_SESSION_TYPE=session, WAYLAND_DISPLAY="")
            self.assertNotEqual(self.run_screen("root").returncode, 0)
            self.assertFalse((self.home / "called").exists())
            self.assertEqual(images.read_text(), "keep")

    def test_invalid_mode_fails(self):
        images = self.home / "Images"
        images.rmdir()
        result = self.run_screen("other")
        self.assertEqual(result.returncode, 2)
        self.assertIn("Usage: screen root|area", result.stderr)
        self.assertFalse(images.exists())
        self.assertFalse((self.home / "clipboard").exists())


if __name__ == "__main__":
    unittest.main()
