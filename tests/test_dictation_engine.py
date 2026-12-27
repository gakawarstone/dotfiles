from concurrent.futures import ThreadPoolExecutor
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
import io
import json
import os
from pathlib import Path
import tempfile
import threading
import unittest
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "bins/dictation-engine"


class DictationEngineTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        spec = spec_from_loader("engine", SourceFileLoader("engine", str(SCRIPT)))
        self.engine = module_from_spec(spec)
        spec.loader.exec_module(self.engine)
        root = Path(tmp.name)
        self.engine.STATE = root / "state/engine"
        self.engine.DATA = root / "data"
        self.engine.CODEX = root / "codex"
        self.engine.CODEX.mkdir()
        (self.engine.CODEX / "auth.json").write_text(
            json.dumps({"tokens": {"access_token": "token", "account_id": "account"}}))
        self.recordings = self.engine.DATA / "recordings"
        self.recordings.mkdir(parents=True)
        self.engine.notify = self.notify = mock.Mock()
        self.engine.urlopen = self.urlopen = mock.MagicMock()

    def record(self, name, age=0):
        path = self.recordings / name
        path.write_bytes(name.encode())
        modified = self.engine.time.time() - age
        os.utime(path, (modified, modified))

    def answer(self, text):
        self.urlopen.return_value.__enter__.return_value = io.StringIO(json.dumps({"text": text}))

    def hook(self, text="local"):
        with mock.patch("sys.stdin", io.StringIO(text)), mock.patch("sys.stdout", io.StringIO()) as out:
            self.engine.hook()
        return out.getvalue()

    def test_stays_local_by_default(self):
        self.record("handy-1.wav")
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_not_called()

    def test_sends_the_newest_recording_after_the_toggle(self):
        self.record("handy-1.wav", age=5)
        self.engine.toggle()
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_not_called()
        self.record("handy-2.wav")
        self.answer(" remote ")
        self.assertEqual(self.hook(), "remote")
        self.assertIn(b"handy-2.wav", self.urlopen.call_args.args[0].data)
        self.engine.toggle()
        self.assertEqual(self.hook(), "local")

        self.engine.toggle()
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_called_once()
        self.record("handy-3.wav")
        self.answer("new")
        self.assertEqual(self.hook(), "new")

    def test_concurrent_hooks_claim_once(self):
        self.engine.toggle()
        self.record("handy-1.wav")
        self.answer("remote")
        start = threading.Barrier(2)

        def run():
            start.wait()
            self.engine.hook()

        with mock.patch("sys.stdin") as stdin, mock.patch("sys.stdout") as stdout:
            stdin.read.return_value = "local"
            with ThreadPoolExecutor(2) as pool:
                hooks = [pool.submit(run) for _ in range(2)]
                for hook in hooks:
                    hook.result()
            self.assertCountEqual(stdout.write.call_args_list, [mock.call("local"), mock.call("remote")])
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_called_once()

    def test_legacy_and_invalid_state_stay_local(self):
        self.engine.STATE.parent.mkdir()
        for raw in (b"openai\n", b"\xff", b"{}", b'{"after_ns": -1, "seen": []}'):
            self.engine.STATE.write_bytes(raw)
            self.record("handy-1.wav")
            self.assertEqual(self.hook(), "local")
            self.engine.toggle()
            self.assertEqual(self.engine.STATE.read_text(), "local\n")
        self.urlopen.assert_not_called()

    def test_ambiguous_and_future_files_stay_local(self):
        self.engine.toggle()
        self.record("handy-1.wav")
        self.record("handy-2.wav")
        self.assertEqual(self.hook(), "local")
        (self.recordings / "handy-2.wav").unlink()
        self.record("handy-1.wav")  # Touching a previously seen file cannot qualify it.
        self.assertEqual(self.hook(), "local")
        self.record("handy-3.wav", age=-60)
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_not_called()

    def test_failures_keep_the_local_text(self):
        self.engine.toggle()
        self.assertEqual(self.hook(), "local")  # No recording.
        self.record("handy-1.wav", age=3600)
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_not_called()
        self.record("handy-2.wav")
        self.urlopen.side_effect = OSError("offline")
        self.assertEqual(self.hook(), "local")
        self.urlopen.side_effect = None
        self.assertEqual(self.hook(), "local")
        self.urlopen.assert_called_once()
        self.record("handy-3.wav")
        self.answer("")
        self.assertEqual(self.hook(), "local")
        self.assertEqual(self.notify.call_count, 6)


if __name__ == "__main__":
    unittest.main()
