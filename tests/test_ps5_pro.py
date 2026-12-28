"""Run the PS5 launchers without contacting a console, PSN, monitor or desktop."""
import contextlib
import io
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import types
import unittest
from unittest.mock import MagicMock, patch


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "bins/ps5-pro"
GAME_SCRIPT = ROOT / "bins/ps5-game"
GAME_LAUNCHER = ROOT / "configs/ps5-pro/.local/share/gta-vi-ps5/launch.py"


class HdmiTests(unittest.TestCase):
    def test_selected_profile_is_used_without_changing_the_original(self):
        flatpak = ".var/app/io.github.streetpea.Chiaki4deck/config/Chiaki"
        for native, config in (("/bin/chiaki", ".config/Chiaki"), (None, flatpak)):
            with self.subTest(native=native):
                self.check_session(native, config)

    def check_session(self, native, config):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            directory = home / config
            directory.mkdir(parents=True)
            (directory / "Chiaki.conf").write_text("[settings]\ncurrent_profile=player\n")
            selected = directory / "Chiaki-player.conf"
            original = "[registered_hosts]\n1\\server_nickname=console\n[settings]\naudio_video_disabled=0\n"
            selected.write_text(original)

            def launch(command):
                self.assertEqual(command[command.index("--profile") + 1], "player")
                self.assertEqual(command[-3:-1], ["stream", "console"])
                config_home = next(arg for arg in command if arg.startswith("XDG_CONFIG_HOME="))
                settings = (Path(config_home.split("=", 1)[1]) / "Chiaki" / selected.name).read_text()
                self.assertIn("audio_video_disabled=2", settings)
                process = MagicMock()
                process.__enter__.return_value.wait.return_value = 0
                return process

            with (
                patch.dict(os.environ, {"HOME": tmp, "XDG_RUNTIME_DIR": tmp}, clear=True),
                patch.object(sys, "argv", [str(SCRIPT), "--hdmi"]),
                patch("shutil.which", return_value=native),
                patch("subprocess.run", return_value=subprocess.CompletedProcess([], 0, "State: ready")) as run,
                patch("subprocess.Popen", side_effect=launch) as popen,
                self.assertRaises(SystemExit) as exit_status,
            ):
                runpy.run_path(str(SCRIPT), run_name="__main__")
            self.assertEqual(exit_status.exception.code, 0)
            popen.assert_called_once()
            for call in run.call_args_list:
                self.assertNotIn("kill", call.args[0])
                self.assertNotIn("wakeup", call.args[0])
            self.assertEqual(selected.read_text(), original)
            self.assertEqual(list(home.glob("ps5-hdmi-*")), [])


class ArgumentTests(unittest.TestCase):
    def run_script(self, *args):
        """Return the exit code, output and mocks. Nothing outside the process runs."""
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(os.environ, {"HOME": tmp, "XDG_RUNTIME_DIR": tmp}, clear=True),
            patch.object(sys, "argv", [str(SCRIPT), *args]),
            patch("shutil.which", return_value="/bin/chiaki"),
            patch("subprocess.run", return_value=subprocess.CompletedProcess([], 0, "State: ready")) as run,
            patch("subprocess.Popen") as popen,
            patch("os.execv") as execv,
            patch("os.kill") as kill,
            contextlib.redirect_stdout(io.StringIO()) as stdout,
            contextlib.redirect_stderr(io.StringIO()) as stderr,
        ):
            config = Path(tmp) / ".config/Chiaki/Chiaki.conf"
            config.parent.mkdir(parents=True)
            config.write_text("[registered_hosts]\n1\\rp_regist_key=@ByteArray(0123abcd)\n")
            code = None
            try:
                runpy.run_path(str(SCRIPT), run_name="__main__")
            except SystemExit as error:
                code = error.code
            popen.assert_not_called()
            kill.assert_not_called()
        return code, stdout.getvalue(), stderr.getvalue(), run, execv

    def test_help_does_not_touch_the_console(self):
        for flag in ("--help", "-h"):
            with self.subTest(flag=flag):
                code, stdout, _, run, execv = self.run_script(flag)
                self.assertEqual(code, 0)
                self.assertIn("--hdmi", stdout)
                self.assertIn("--check", stdout)
                run.assert_not_called()
                execv.assert_not_called()

    def test_unknown_arguments_do_not_touch_the_console(self):
        for args in (["--status"], ["gws"], [""], ["--hdm"], ["--hdmi", "gws", "extra"],
                     ["--check", "--unknown"], ["--check", "--hdmi"]):
            with self.subTest(args=args):
                code, _, stderr, run, execv = self.run_script(*args)
                self.assertEqual(code, 2)
                self.assertIn("usage:", stderr)
                run.assert_not_called()
                execv.assert_not_called()

    def test_no_arguments_open_chiaki(self):
        _, _, _, run, execv = self.run_script()
        self.assertIn("discover", run.call_args.args[0])
        execv.assert_called_once_with("/bin/chiaki", ["/bin/chiaki"])

    def test_check_only_reports_the_state(self):
        code, stdout, _, run, execv = self.run_script("--check")
        self.assertEqual(code, 0)
        self.assertIn("State: ready", stdout)
        run.assert_called_once()
        self.assertIn("discover", run.call_args.args[0])
        execv.assert_not_called()


class GameTests(unittest.TestCase):
    def run_launcher(self, *args):
        cloud = types.ModuleType("cloud")
        cloud.CloudError = type("CloudError", (RuntimeError,), {})
        cloud.CloudAuthorizationError = type("CloudAuthorizationError", (cloud.CloudError,), {})
        cloud.SonyConsoleService = MagicMock()
        psnawp = types.ModuleType("psnawp_api")
        psnawp.PSNAWP = MagicMock()
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(os.environ, {"HOME": tmp, "XDG_RUNTIME_DIR": tmp}, clear=True),
            patch.dict(sys.modules, {"cloud": cloud, "psnawp_api": psnawp}),
            patch.object(sys, "argv", [str(GAME_LAUNCHER), *args]),
            patch("subprocess.run") as run,
            contextlib.redirect_stdout(io.StringIO()),
            contextlib.redirect_stderr(io.StringIO()),
            self.assertRaises(SystemExit) as exit_status,
        ):
            runpy.run_path(str(GAME_LAUNCHER), run_name="__main__")
        run.assert_not_called()
        psnawp.PSNAWP.assert_not_called()
        cloud.SonyConsoleService.assert_not_called()
        return exit_status.exception.code

    def test_help_and_unknown_arguments_do_not_launch_a_game(self):
        self.assertEqual(self.run_launcher("--help"), 0)
        for args in (["--unknown"], ["no-such-game"], ["gta-vi", "extra"]):
            with self.subTest(args=args):
                self.assertEqual(self.run_launcher(*args), 2)

    def test_wrapper_passes_arguments_to_the_launcher(self):
        with tempfile.TemporaryDirectory() as tmp:
            uv = Path(tmp) / "uv"
            uv.write_text("#!/bin/sh\nprintf '%s\\n' \"$@\"\n")
            uv.chmod(0o755)
            # Only the fake uv is on PATH, so the real launcher cannot start.
            result = subprocess.run(
                [shutil.which("sh"), str(GAME_SCRIPT), "--help", "two words"],
                env={"HOME": tmp, "PATH": tmp}, capture_output=True, text=True, check=True,
            )
        self.assertEqual(result.stdout.splitlines(), [
            "run", "--no-project", "--script", f"{tmp}/.local/share/gta-vi-ps5/launch.py",
            "--help", "two words",
        ])


if __name__ == "__main__":
    unittest.main()
