import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/toggle_theme"
GTK_HELPER = Path(__file__).resolve().parents[1] / "scripts/sync_gtk_theme.sh"


class ToggleThemeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        home = Path(self.tmp.name)
        repo = home / "dotfiles"
        self.hypr = repo / "configs/hyprland/.config/hypr"
        self.foot = repo / "configs/foot/.config/foot"
        self.shell = repo / "configs/quickshell/.config/quickshell"
        for directory in (self.hypr, self.foot, self.shell, repo / "scripts", home / "bin"):
            directory.mkdir(parents=True)
        for directory, name in ((self.hypr, "theme.conf"), (self.hypr, "hyprpaper.conf"),
                                (self.foot, "theme.ini"), (self.shell, "Theme.qml")):
            (directory / name).symlink_to("mocha.conf")
        for name in ("gdbus", "gsettings", "pgrep"):
            self.command(home / "bin" / name, "exit 1")
        self.command(home / "bin/hyprctl", "exit 0")
        self.command(repo / "scripts/sync_okular_theme.sh", "exit 0")
        # Do not let real desktop helpers from the user's PATH enter the test.
        for tool in ("bash", "cat", "jq", "ln", "mkdir", "readlink"):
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
        return subprocess.run(["bash", str(SCRIPT)], env=self.env, capture_output=True)

    def test_switches_symlinks(self):
        self.assertEqual(self.run_toggle().returncode, 0)
        self.assertEqual(os.readlink(self.hypr / "theme.conf"), "latte.conf")
        self.assertEqual(os.readlink(self.foot / "theme.ini"), "latte.ini")
        self.assertEqual(os.readlink(self.shell / "Theme.qml"), "Latte.qml")

    def test_preserves_regular_file_without_changing_other_links(self):
        target = self.foot / "theme.ini"
        target.unlink()
        target.write_text("local theme")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(target.read_text(), "local theme")
        self.assertEqual(os.readlink(self.hypr / "theme.conf"), "mocha.conf")

    def test_link_failure_stops_switching(self):
        self.command(self.bin / "ln", "exit 1")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(os.readlink(self.hypr / "theme.conf"), "mocha.conf")
        self.assertEqual(os.readlink(self.foot / "theme.ini"), "mocha.conf")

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
        state = Path(self.env["HOME"]) / "theme"
        (state / "latte").mkdir(parents=True)
        (state / "current").symlink_to("mocha")
        self.env["DOTFILES_THEME_STATE"] = str(state)
        marker = self.bin / "reloaded"
        self.command(self.bin / "sync_okular_theme", "exit 9")
        self.command(self.bin / "hyprctl", f'printf "%s" "$1" > "{marker}"')
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual((state / "current").readlink(), Path("latte"))
        self.assertEqual(marker.read_text(), "reload")

    def test_switches_gtk_and_preserves_conflicting_state(self):
        home = Path(self.env["HOME"])
        local_bin = home / ".local/bin"
        local_bin.mkdir(parents=True)
        self.command(local_bin / "sync_gtk_theme", f'exec bash {shlex.quote(str(GTK_HELPER))} "$@"')
        palettes = home / ".local/share/dotfiles-gtk"
        palettes.mkdir(parents=True)
        for theme in ("mocha", "latte"):
            (palettes / f"{theme}.css").write_text(theme)
        result = self.run_toggle()
        self.assertEqual(result.returncode, 0, result.stderr)
        current = home / ".local/state/dotfiles-gtk/current.css"
        self.assertEqual(current.read_text(), "latte")
        current.unlink()
        current.write_text("local")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(current.read_text(), "local")
        self.assertEqual(os.readlink(self.hypr / "theme.conf"), "latte.conf")

    def test_broken_managed_gtk_helper_stops_switch(self):
        local_bin = Path(self.env["HOME"]) / ".local/bin"
        local_bin.mkdir(parents=True)
        (local_bin / "sync_gtk_theme").symlink_to("missing")
        self.assertNotEqual(self.run_toggle().returncode, 0)
        self.assertEqual(os.readlink(self.hypr / "theme.conf"), "mocha.conf")

    def test_waits_for_the_running_panels_to_exit_before_restarting(self):
        calls = self.bin / 'calls'
        polls = self.bin / 'polls'
        (self.shell / 'shell.qml').touch()
        self.command(self.bin / 'sleep', 'exit 0')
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
            'list --json', 'list --json', '--no-duplicate --daemonize',
        ])


if __name__ == "__main__":
    unittest.main()
