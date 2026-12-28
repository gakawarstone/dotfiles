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
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            wrapper = home / ".local/bin/chiaki-ng-framegen"
            wrapper.parent.mkdir(parents=True)
            wrapper.touch(mode=0o700)
            directory = home / ".config/chiaki-ng-framegen/Chiaki"
            directory.mkdir(parents=True)
            (directory / "Chiaki.conf").write_text("[settings]\ncurrent_profile=player\n")
            selected = directory / "Chiaki-player.conf"
            original = "[registered_hosts]\n1\\server_nickname=console\n[settings]\nframe_generation=true\n"
            selected.write_text(original)

            def launch(command, *, env):
                self.assertEqual(command[command.index("--profile") + 1], "player")
                self.assertEqual(command[-3:-1], ["stream", "console"])
                copy = Path(env["XDG_CONFIG_HOME"]) / "chiaki-ng-framegen/Chiaki" / selected.name
                settings = copy.read_text()
                self.assertIn("audio_video_disabled=2", settings)
                self.assertIn("frame_generation=false", settings)
                process = MagicMock()
                process.__enter__.return_value.wait.return_value = 0
                return process

            with (
                patch.dict(os.environ, {"HOME": tmp, "XDG_RUNTIME_DIR": tmp}, clear=True),
                patch.object(sys, "argv", [str(SCRIPT), "--hdmi"]),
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
