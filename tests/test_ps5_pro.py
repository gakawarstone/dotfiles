"""Run the HDMI launcher without contacting a console, monitor or desktop."""
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import MagicMock, patch


SCRIPT = Path(__file__).resolve().parents[1] / "bins/ps5-pro"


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


if __name__ == "__main__":
    unittest.main()
