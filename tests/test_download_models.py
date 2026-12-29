import hashlib
import json
import os
import subprocess
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/download-models.sh"
CONTENT = bytes(range(256)) * 400


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        server = self.server
        start = int(self.headers.get("Range", "bytes=0-")[6:].split("-")[0])
        server.starts.append(start)
        if self.path != "/model.gguf":
            self.send_error(404)
            return
        self.send_response(206 if start else 200)
        self.send_header("Content-Length", str(len(CONTENT) - start))
        if start:
            self.send_header(
                "Content-Range", f"bytes {start}-{len(CONTENT) - 1}/{len(CONTENT)}"
            )
        self.end_headers()
        end = server.drops.pop(0) if server.drops else len(CONTENT)
        self.wfile.write(CONTENT[start:end])

    def log_message(self, *args):
        pass


class DownloadModelsTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)
        self.models = self.home / ".local/share/llama/models"
        self.models.mkdir(parents=True)
        self.file = self.models / "model.gguf"
        self.part = self.models / "model.gguf.part"

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.starts = []
        self.server.drops = []
        threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.set_free_space(10**12)

    def set_free_space(self, size):
        fake = self.home / "bin/df"
        fake.parent.mkdir(exist_ok=True)
        fake.write_text(f"#!/bin/sh\necho Avail\necho {size}\n")
        fake.chmod(0o755)

    def run_script(self, path="/model.gguf", sha256=None):
        return self.run_manifest({"test": {"model": self.model(path, sha256)}})

    def model(self, path="/model.gguf", sha256=None):
        return {
            "name": "model.gguf",
            "url": f"http://127.0.0.1:{self.server.server_port}{path}",
            "size": len(CONTENT),
            "sha256": sha256 or hashlib.sha256(CONTENT).hexdigest(),
        }

    def run_manifest(self, entries):
        manifest = self.home / "manifest.json"
        manifest.write_text(json.dumps(entries))
        env = os.environ | {
            "HOME": str(self.home),
            "PATH": f"{self.home / 'bin'}:{os.environ['PATH']}",
            "no_proxy": "*",
        }
        return subprocess.run(
            ["bash", str(SCRIPT), str(manifest)],
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )

    def test_rejects_duplicate_names_before_verifying_or_downloading(self):
        model = self.model()
        self.file.write_bytes(CONTENT)
        missing = dict(model, name="missing.gguf")
        for duplicate in ({"model": model}, {"model": missing, "mmproj": dict(model, size=1)}):
            with self.subTest(duplicate=duplicate):
                result = self.run_manifest({"first": {"model": model}, "second": duplicate})
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("Duplicate filename: model.gguf", result.stderr)
                self.assertNotIn("Verifying", result.stdout)
                self.assertEqual(self.server.starts, [])

    def test_resumes_a_dropped_connection_and_then_only_verifies(self):
        # Record the retry delay without making the test wait for it.
        sleep = self.home / "bin/sleep"
        sleep.write_text('#!/bin/sh\necho "$@" >> "$HOME/delays"\n')
        sleep.chmod(0o755)
        self.server.drops = [1000]
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.server.starts, [0, 1000])
        self.assertEqual((self.home / "delays").read_text(), "1\n")
        self.assertEqual(self.file.read_bytes(), CONTENT)
        self.assertFalse(self.part.exists())

        self.assertEqual(self.run_script().returncode, 0)
        self.assertEqual(self.server.starts, [0, 1000])

    def test_continues_the_partial_file_of_an_earlier_run(self):
        self.part.write_bytes(CONTENT[:5000])
        self.assertEqual(self.run_script().returncode, 0)
        self.assertEqual(self.server.starts, [5000])
        self.assertEqual(self.file.read_bytes(), CONTENT)

    def test_deletes_a_download_with_a_wrong_checksum(self):
        result = self.run_script(sha256="0" * 64)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Checksum mismatch", result.stderr)
        self.assertEqual(list(self.models.iterdir()), [])

    def test_keeps_the_partial_file_after_an_http_error(self):
        self.part.write_bytes(CONTENT[:5000])
        self.assertNotEqual(self.run_script(path="/missing").returncode, 0)
        self.assertEqual(self.server.starts, [5000])
        self.assertEqual(self.part.read_bytes(), CONTENT[:5000])
        self.assertFalse(self.file.exists())

    def test_requires_free_space(self):
        self.set_free_space(5 * 1024**3)
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Not enough space", result.stderr)
        self.assertEqual(self.server.starts, [])

    def test_reports_a_broken_file_without_touching_it(self):
        broken = b"x" * len(CONTENT)
        self.file.write_bytes(broken)
        result = self.run_script()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Checksum mismatch", result.stderr)
        self.assertEqual(self.file.read_bytes(), broken)
        self.assertEqual(self.server.starts, [])


if __name__ == "__main__":
    unittest.main()
