"""Dictate recorded speech with fake recording, typing and notification programs."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

PROGRAM = shutil.which("dictate")
# Has ru.raw, en.raw and de.raw with samples as parec records them.
SPEECH = os.environ.get("DICTATE_SPEECH")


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

    def start(self, samples):
        """Starts a recording and waits until it has read the samples."""
        (self.root / "speech.raw").write_bytes(samples)
        process = subprocess.Popen([PROGRAM, "toggle"], env=self.env, stderr=subprocess.PIPE, text=True)
        self.addCleanup(process.stderr.close)
        self.addCleanup(process.kill)
        deadline = time.monotonic() + 10
        while not (self.notes.exists() and "Recording" in self.notes.read_text()):
            self.assertLess(time.monotonic(), deadline, "the recording did not start")
            time.sleep(0.02)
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
        self.notes.unlink(missing_ok=True)
        process = self.start(speech(language))
        self.assertEqual(self.run_command("toggle").returncode, 0)
        self.assertEqual(process.wait(timeout=30), 0)
        self.assertIn(word, self.typed.read_text().lower())
        self.assertFalse(self.recording.exists())
        self.assert_parec_stopped()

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

    def test_cancel_without_a_recording_does_nothing(self):
        self.assertEqual(self.run_command("cancel").returncode, 0)
        self.assertFalse(self.notes.exists())

    def test_silence_types_nothing(self):
        # A recording may also be empty, when the shortcut is pressed twice at once.
        for model in ("parakeet", "tinyasr"):
            self.settings(f'{{"model": "{model}"}}')
            for samples in (b"", bytes(320), bytes(32000)):
                with self.subTest(model=model, size=len(samples)):
                    self.notes.unlink(missing_ok=True)
                    process = self.start(samples)
                    self.run_command("toggle")
                    self.assertEqual(process.wait(timeout=30), 0)
                    self.assertFalse(self.typed.exists())
                    self.assertIn("No speech recognized", self.notes.read_text())

    def test_a_failure_keeps_the_recording(self):
        self.fake("wtype", "echo no window >&2; exit 1")
        process = self.start(speech("en"))
        self.run_command("toggle")
        self.assertEqual(process.wait(timeout=30), 1)
        self.assertIn("no window", process.stderr.read())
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


if __name__ == "__main__":
    unittest.main()
