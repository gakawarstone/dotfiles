import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/toggle_theme"


class ToggleThemeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        home = Path(self.tmp.name)
        repo = home / "dotfiles"
        self.shell = home / ".config/quickshell"
        for directory in (self.shell, repo / "scripts", home / "bin"):
            directory.mkdir(parents=True)
        self.state = home / ".local/state/dotfiles-theme"
        for name in ("mocha", "latte"):
            palette = self.state / name
            palette.mkdir(parents=True)
            for file in ("theme.conf", "hyprpaper.conf", "swaylock.conf", "Theme.qml", "foot.ini", "gtk.css"):
                (palette / file).write_text(name)
        self.current = self.state / "current"
        self.current.symlink_to("mocha")
        for name in ("gdbus", "gsettings", "pgrep"):
            self.command(home / "bin" / name, "exit 1")
        self.command(home / "bin/hyprctl", "exit 0")
        self.command(repo / "scripts/sync_okular_theme.sh", "exit 0")
        # Do not let real desktop helpers from the user's PATH enter the test.
        for tool in ("bash", "cat", "flock", "jq", "ln", "mkdir", "readlink", "sleep"):
            (home / "bin" / tool).symlink_to(shutil.which(tool))
        self.env = dict(os.environ, HOME=str(home), PATH=str(home / "bin"),
                        XDG_CONFIG_HOME=str(home / ".config"), XDG_STATE_HOME=str(home / ".local/state"),
                        XDG_DATA_HOME=str(home / ".local/share"), DOTFILES_THEME_STATE="")
        self.bin = home / "bin"

    @staticmethod
    def command(path, content):
        path.unlink(missing_ok=True)
        path.write_text("#!/bin/sh\n" + content + "\n")
        path.chmod(0o755)

    def run_toggle(self):
        return subprocess.run(["bash", str(SCRIPT)], env=self.env, capture_output=True, timeout=5)

    def test_lock_failure_preserves_selection(self):
        self.command(self.bin / "flock", "exit 1")
        self.command(self.bin / "readlink", 'echo read > "$HOME/bin/read"; echo mocha')
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertFalse((self.bin / "read").exists())
        self.assertEqual(self.current.readlink(), Path("mocha"))

    def test_overlapping_toggles_finish_updates_in_order(self):
        (self.shell / "shell.qml").touch()
        self.command(self.bin / "sync_okular_theme", 'echo "okular $1" >> "$HOME/calls"')
        self.command(self.bin / "qs", '''
theme=$(readlink "$XDG_STATE_HOME/dotfiles-theme/current")
if [ "$theme" = latte ]; then
    echo ready > "$HOME/ready"
    read -r release
fi
echo "qs $theme" >> "$HOME/calls"
echo 'No running instances for "shell.qml"'
''')
        home = Path(self.env["HOME"])
        cmd = ["bash", str(SCRIPT)]
        with subprocess.Popen(cmd, env=self.env, stdin=subprocess.PIPE) as first:
            for _ in range(100):
                if (home / "ready").exists():
                    break
                time.sleep(0.02)
            self.assertTrue((home / "ready").exists())
            with subprocess.Popen(cmd, env=self.env, stdin=subprocess.DEVNULL) as second:
                try:
                    with self.assertRaises(subprocess.TimeoutExpired):
                        second.wait(0.25)
                    self.assertEqual(self.current.readlink(), Path("latte"))
                finally:
                    first.communicate(b"continue\n", timeout=5)
                self.assertEqual(first.returncode, 0)
                self.assertEqual(second.wait(5), 0)
        self.assertEqual(self.current.readlink(), Path("mocha"))
        self.assertEqual((home / "calls").read_text().splitlines(), [
            "okular latte", "qs latte", "okular mocha", "qs mocha",
        ])

    def test_switches_all_palettes_without_writing_to_checkout(self):
        legacy = Path(self.env["HOME"]) / "dotfiles/configs/hyprland/.config/hypr/theme.conf"
        legacy.parent.mkdir(parents=True)
        legacy.symlink_to("mocha.conf")
        for theme in ("latte", "mocha"):
            self.assertEqual(self.run_toggle().returncode, 0)
            self.assertEqual(self.current.readlink(), Path(theme))
            self.assertEqual((self.current / "gtk.css").read_text(), theme)
            self.assertEqual(legacy.readlink(), Path("mocha.conf"))

    def test_preserves_local_selector_and_unknown_link(self):
        self.current.unlink()
        self.current.write_text("custom")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.read_text(), "custom")
        self.current.unlink()
        self.current.symlink_to("other")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.readlink(), Path("other"))

    def test_incomplete_palette_preserves_selection(self):
        (self.state / "latte/gtk.css").unlink()
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.readlink(), Path("mocha"))

    def test_missing_swaylock_config_preserves_selection(self):
        (self.state / "latte/swaylock.conf").unlink()
        result = self.run_toggle()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"latte/swaylock.conf", result.stderr)
        self.assertEqual(self.current.readlink(), Path("mocha"))

    def test_link_failure_stops_switching(self):
        self.command(self.bin / "ln", "exit 1")
        self.command(self.bin / "sync_okular_theme", 'echo called > "$HOME/called"')
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.readlink(), Path("mocha"))
        self.assertFalse((Path(self.env["HOME"]) / "called").exists())

    def test_failed_portal_write_is_reported(self):
        self.command(self.bin / "gsettings", '''
case "$1" in
    writable) echo true ;;
    set) echo "$4" > "$HOME/preference"; exit 1 ;;
esac
''')
        result = self.run_toggle()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"gsettings", result.stderr)
        self.assertEqual((Path(self.env["HOME"]) / "preference").read_text(), "prefer-light\n")

    def test_first_okular_write_fails_but_all_keys_are_attempted(self):
        helper = SCRIPT.parents[1] / "scripts/sync_okular_theme.sh"
        (self.bin / "sync_okular_theme").symlink_to(helper)
        self.command(self.bin / "kwriteconfig6", '''
echo "$6" >> "$HOME/keys"
[ "$6" != ColorScheme ]
''')
        result = self.run_toggle()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"Okular", result.stderr)
        self.assertEqual((Path(self.env["HOME"]) / "keys").read_text().splitlines(), [
            "ColorScheme", "ChangeColors", "RenderMode", "RecolorForeground",
            "RecolorBackground", "UseCustomBackgroundColor", "BackgroundColor",
        ])

    def test_reports_multiple_failures_through_last_component(self):
        (self.shell / "shell.qml").touch()
        for name in ("sync_okular_theme", "hyprctl", "pkill", "qs"):
            self.command(self.bin / name, "exit 1")
        self.command(self.bin / "pgrep", "exit 0")
        self.command(self.bin / "hyprpaper", "exit 0")
        result = self.run_toggle()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.current.readlink(), Path("latte"))
        for name in (b"Okular", b"Hyprland", b"hyprpaper", b"foot", b"Quickshell"):
            self.assertIn(name, result.stderr)

    def test_skips_unavailable_components(self):
        (self.bin / "gsettings").unlink()
        (self.shell / "shell.qml").touch()
        (self.bin / "sync_okular_theme").symlink_to(SCRIPT.parents[1] / "scripts/sync_okular_theme.sh")
        result = self.run_toggle()
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stderr, b"")

    def test_uses_managed_okular_helper_when_available(self):
        marker = Path(self.env["HOME"]) / "managed-theme"
        self.command(self.bin / "sync_okular_theme", f'printf "%s" "$1" > "{marker}"')
        self.assertEqual(self.run_toggle().returncode, 0)
        self.assertEqual(marker.read_text(), "latte")

    def test_falls_back_to_checkout_helper(self):
        marker = Path(self.env["HOME"]) / "checkout-theme"
        helper = Path(self.env["HOME"]) / "dotfiles/scripts/sync_okular_theme.sh"
        self.command(helper, f'printf "%s" "$1" > "{marker}"')
        self.assertEqual(self.run_toggle().returncode, 0)
        self.assertEqual(marker.read_text(), "latte")

    def test_reports_okular_failure_and_still_reloads_hyprland(self):
        self.env["DOTFILES_THEME_STATE"] = str(self.state)
        marker = self.bin / "reloaded"
        self.command(self.bin / "sync_okular_theme", "exit 9")
        self.command(self.bin / "hyprctl", f'printf "%s" "$1" > "{marker}"')
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.readlink(), Path("latte"))
        self.assertEqual(marker.read_text(), "reload")

    def test_starts_missing_hyprpaper_without_leaking_lock(self):
        marker = self.bin / "wallpaper-started"
        self.command(self.bin / "hyprpaper", f'''
echo started > "{marker}"
while [ -f "{marker}" ]; do sleep 0.1; done
''')
        self.assertEqual(self.run_toggle().returncode, 0)
        for _ in range(50):
            if marker.exists():
                break
            time.sleep(0.1)
        self.assertTrue(marker.exists())
        (self.bin / "hyprpaper").unlink()
        self.assertEqual(self.run_toggle().returncode, 0)
        self.assertEqual(self.current.readlink(), Path("mocha"))

    def test_starts_hyprpaper_that_exits_before_the_kill(self):
        marker = self.bin / "wallpaper-started"
        self.command(self.bin / "pgrep", '[ "$4" = hyprpaper ]')
        self.command(self.bin / "pkill", "exit 1")
        self.command(self.bin / "hyprpaper", f'echo started > "{marker}"')
        self.assertIn(b"hyprpaper", self.run_toggle().stderr)
        for _ in range(50):
            if marker.exists():
                break
            time.sleep(0.1)
        self.assertTrue(marker.exists())

    def test_stuck_panel_does_not_get_a_duplicate(self):
        (self.shell / "shell.qml").touch()
        self.command(self.bin / "sleep", "exit 0")
        self.command(self.bin / "qs", """
            case "$1" in
                list) echo '[{"id":"stuck"}]' ;;
                kill) exit 0 ;;
                *) echo started > "$HOME/duplicate" ;;
            esac
        """)
        result = self.run_toggle()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"did not stop", result.stderr)
        self.assertFalse((Path(self.env["HOME"]) / "duplicate").exists())

    def test_waits_for_the_running_panels_to_exit_before_restarting(self):
        calls = self.bin / 'calls'
        polls = self.bin / 'polls'
        (self.shell / 'shell.qml').touch()
        self.command(self.bin / 'sleep', 'exit 0')
        self.command(self.bin / 'systemd-run', f"""echo "systemd-run $*" >> '{calls}'""")
        self.command(self.bin / 'qs', f'''\
printf '%s\\n' "$*" >> '{calls}'
case "$*" in
    'list --json')
        count=$(cat '{polls}' 2>/dev/null || echo 0)
        echo "$((count + 1))" > '{polls}'
        if [ "$count" -lt 2 ]; then
            echo '[{{"id":"panel-1"}},{{"id":"panel-2"}}]'
        else
            echo 'No running instances for "shell.qml"'
        fi
        ;;
esac
''')
        result = self.run_toggle()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls.read_text().splitlines(), [
            'list --json', 'kill --id panel-1', 'kill --id panel-2',
            'list --json', 'list --json',
            f'systemd-run --user --collect --service-type=exec --property=Restart=on-failure --setenv=XDG_SESSION_TYPE=wayland {self.bin}/qs --no-duplicate',
        ])


if __name__ == "__main__":
    unittest.main()
