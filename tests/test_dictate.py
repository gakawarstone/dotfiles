"""Dictate recorded speech with fake programs and a fake popup."""

import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import tempfile
import threading
import time
import unittest

PROGRAM = shutil.which("dictate")
# Has ru.raw, en.raw and de.raw with samples as parec records them.
SPEECH = os.environ.get("DICTATE_SPEECH")


class Popup:
    """Collects what dictate tells the popup of Quickshell. An empty line marks a closed connection."""

    def __init__(self, path):
        self.lines = []
        self.drop = False
        self.server = socket.socket(socket.AF_UNIX)
        self.server.bind(str(path))
        self.server.listen()
        threading.Thread(target=self.accept, daemon=True).start()

    def accept(self):
        while True:
            try:
                connection, _ = self.server.accept()
            except OSError:
                return
            with connection, connection.makefile(encoding="utf-8") as lines:
                for line in lines:
                    self.lines.append(line.rstrip("\n"))
                    if self.drop:
                        break
            self.lines.append("")

    def close(self):
        if self.server.fileno() >= 0:
            self.server.shutdown(socket.SHUT_RDWR)
            self.server.close()

    def states(self):
        return [line for line in self.lines if not line.startswith("level ")]


def speech(language):
    return Path(SPEECH, f"{language}.raw").read_bytes()


@unittest.skipUnless(PROGRAM and SPEECH, "dictate is not in PATH or DICTATE_SPEECH is not set")
class DictateTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.typed = self.root / "typed"
        self.notes = self.root / "notes"
        self.recording = self.root / "state/dotfiles/dictation.wav"
        self.fake("parec", f"echo $$ > '{self.root}/parec.pid'\ncat '{self.root}/speech.raw'\nexec sleep 30")
        self.fake("wtype", f"printf %s \"$4\" > '{self.typed}'")
        self.fake("notify-send", f"echo \"$5\" >> '{self.notes}'")
        self.popup = Popup(self.root / "dictate-overlay.sock")
        self.addCleanup(self.popup.close)
        self.env = {
            **os.environ,
            "PATH": f"{self.root}/bin:{os.environ['PATH']}",
            "XDG_CONFIG_HOME": str(self.root / "config"),
            "XDG_RUNTIME_DIR": str(self.root),
            "XDG_STATE_HOME": str(self.root / "state"),
        }

    def fake(self, name, script):
        path = self.root / "bin" / name
        path.parent.mkdir(exist_ok=True)
        path.write_text(f"#!{shutil.which('sh')}\n{script}\n")
        path.chmod(0o755)

    def run_command(self, *arguments):
        return subprocess.run([PROGRAM, *arguments], env=self.env, capture_output=True, text=True, timeout=30)

    def wait_for(self, condition, message):
        deadline = time.monotonic() + 10
        while not condition():
            self.assertLess(time.monotonic(), deadline, message)
            time.sleep(0.02)

    def assert_states(self, *states):
        """The popup saw these states, and then the connection closed."""
        expected = [*states, ""]
        self.wait_for(lambda: len(self.popup.states()) >= len(expected), "the connection stays open")
        self.assertEqual(self.popup.states(), expected)

    def start(self, samples):
        """Starts a recording and waits until it has read the samples."""
        self.popup.lines.clear()
        (self.root / "speech.raw").write_bytes(samples)
        process = subprocess.Popen([PROGRAM, "toggle"], env=self.env, stderr=subprocess.PIPE, text=True)
        self.addCleanup(process.stderr.close)
        self.addCleanup(process.kill)
        self.wait_for(lambda: self.popup.lines[:1] == ["recording"], "the recording did not start")
        time.sleep(0.5)
        return process

    def assert_parec_stopped(self):
        with self.assertRaises(ProcessLookupError):
            os.kill(int((self.root / "parec.pid").read_text()), 0)

    def settings(self, text):
        path = self.root / "config/dictate/settings.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def assert_types(self, language, word):
        process = self.start(speech(language))
        self.assertEqual(self.run_command("toggle").returncode, 0)
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertIn(word, self.typed.read_text().lower())
        self.assertFalse(self.recording.exists())
        self.assert_parec_stopped()
        self.assert_states("recording", "transcribing")
        self.assertFalse(self.notes.exists())

    def test_parakeet_is_the_default(self):
        for language, word in (("ru", "радуга"), ("en", "rainbow"), ("de", "regenbogen")):
            with self.subTest(language):
                self.assert_types(language, word)

    def test_tinyasr_types_russian_and_english(self):
        self.settings('{"model": "tinyasr"}')
        for language, word in (("ru", "радуга"), ("en", "rainbow")):
            with self.subTest(language):
                self.assert_types(language, word)

    def test_the_settings_choose_the_model(self):
        # Only Parakeet knows German.
        german = self.root / "de.wav"
        german.write_bytes(bytes(44) + speech("de"))
        for settings, knows_german in (
            ('{"model": "tinyasr"}', False),
            ('{"model": "parakeet"}', True),
            ('{"model": "unknown"}', True),
            ('{"model": 1}', True),
            ('{"model": "tiny', True),
            ("[]", True),
            ("", True),
        ):
            with self.subTest(settings):
                self.settings(settings)
                text = self.run_command("transcribe", str(german)).stdout.lower()
                self.assertEqual("regenbogen" in text, knows_german, text)

    def test_cancel_types_nothing(self):
        process = self.start(speech("en"))
        self.assertEqual(self.run_command("cancel").returncode, 0)
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertFalse(self.typed.exists())
        self.assertFalse(self.recording.exists())
        self.assert_parec_stopped()
        self.assert_states("recording")

    def test_cancel_stops_the_transcription(self):
        # Long enough to be still busy when the cancel arrives.
        process = self.start(speech("en") * 20)
        self.run_command("toggle")
        self.wait_for(lambda: "transcribing" in self.popup.lines, "the transcription did not start")
        self.wait_for(self.recording.exists, "the recording was not saved")
        time.sleep(0.2)
        started = time.monotonic()
        self.assertEqual(self.run_command("cancel").returncode, 0)
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertLess(time.monotonic() - started, 1)
        self.assertFalse(self.typed.exists())
        self.assertFalse(self.recording.exists())
        self.assert_states("recording", "transcribing")

    def test_the_popup_gets_the_microphone_level(self):
        for samples, loud in ((bytes(32000), False), (speech("en")[32000:64000], True)):
            with self.subTest(loud=loud):
                process = self.start(samples)
                self.run_command("cancel")
                process.wait(timeout=30)
                levels = [line.split()[1:] for line in self.popup.lines if line.startswith("level ")]
                self.assertTrue(levels)
                self.assertTrue(all(len(level) == 9 for level in levels))
                self.assertEqual(any(int(bar) > 20 for level in levels for bar in level), loud)

    def test_the_popup_learns_of_a_crash(self):
        process = self.start(speech("en"))
        process.send_signal(signal.SIGKILL)
        process.wait(timeout=30)
        self.addCleanup(os.kill, int((self.root / "parec.pid").read_text()), signal.SIGTERM)
        self.assert_states("recording")

    def test_dictation_works_without_quickshell(self):
        self.popup.close()
        (self.root / "dictate-overlay.sock").unlink()
        (self.root / "speech.raw").write_bytes(speech("en"))
        process = subprocess.Popen([PROGRAM, "toggle"], env=self.env)
        self.addCleanup(process.kill)
        self.wait_for((self.root / "parec.pid").exists, "the recording did not start")
        time.sleep(0.5)
        self.run_command("toggle")
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertIn("rainbow", self.typed.read_text().lower())

    def test_dictation_survives_a_restart_of_quickshell(self):
        self.popup.drop = True
        self.fake("parec", f"cat '{self.root}/speech.raw'\n"
                  "while :; do head -c 3200 /dev/zero; sleep 0.05; done")
        process = self.start(speech("en"))
        self.run_command("toggle")
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertIn("rainbow", self.typed.read_text().lower())

    def test_cancel_without_a_recording_does_nothing(self):
        self.assertEqual(self.run_command("cancel").returncode, 0)
        self.assertEqual(self.popup.lines, [])

    def test_silence_types_nothing(self):
        # A recording may also be empty, when the shortcut is pressed twice at once.
        for model in ("parakeet", "tinyasr"):
            self.settings(f'{{"model": "{model}"}}')
            for samples in (b"", bytes(320), bytes(32000)):
                with self.subTest(model=model, size=len(samples)):
                    process = self.start(samples)
                    self.run_command("toggle")
                    self.assertEqual(process.wait(timeout=30), 0)
                    self.assertFalse(self.typed.exists())
                    self.assert_states("recording", "transcribing", "silence")

    def test_a_failure_keeps_the_recording(self):
        self.fake("wtype", "echo no window >&2; exit 1")
        process = self.start(speech("en"))
        self.run_command("toggle")
        self.assertEqual(process.wait(timeout=30), 1)
        self.assertIn("no window", process.stderr.read())
        self.assert_states("recording", "transcribing", "", "error wtype failed: no window")
        self.assertEqual(self.recording.stat().st_mode & 0o777, 0o600)
        self.assertIn("rainbow", self.run_command("transcribe", str(self.recording)).stdout.lower())

    def test_the_end_of_the_last_word_is_kept(self):
        self.fake("wtype", "exit 1")
        # The samples after the shortcut arrive only once it was pressed.
        self.fake("parec", f"cat '{self.root}/speech.raw'\n"
                  f"until [ -e '{self.root}/pressed' ]; do sleep 0.01; done\n"
                  "head -c 3200 /dev/zero\nexec sleep 30")
        samples = speech("en")
        process = self.start(samples)
        self.run_command("toggle")
        (self.root / "pressed").touch()
        self.assertEqual(process.wait(timeout=30), 1)
        self.assertEqual(self.recording.stat().st_size, 44 + len(samples) + 3200)

    def test_a_dead_microphone_is_reported(self):
        self.fake("parec", "exit 1")
        process = subprocess.run([PROGRAM, "toggle"], env=self.env, capture_output=True, text=True, timeout=30)
        self.assertEqual(process.returncode, 1)
        self.assertIn("The microphone stopped", process.stderr)
        self.assert_states("recording", "", "error The microphone stopped")

    def test_a_failure_without_quickshell_is_a_notification(self):
        self.popup.close()
        self.fake("parec", "exit 1")
        self.assertEqual(self.run_command("toggle").returncode, 1)
        self.assertEqual(self.notes.read_text(), "Dictation failed\n")


if __name__ == "__main__":
    unittest.main()
