"""Exercise the actual poller with a disposable login and scripted HTTP responses."""
from contextlib import redirect_stderr, redirect_stdout
from io import BytesIO, StringIO
import json
from pathlib import Path
import runpy
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError, URLError


SCRIPTS = Path(__file__).resolve().parents[1] / "configs/quickshell/.config/quickshell/scripts"
USAGE = {"rate_limit": {"primary_window": {"used_percent": 37}}}


class CodexUsageTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.auth = self.home / ".codex/auth.json"
        self.auth.parent.mkdir()
        self.tokens = {"access_token": "old", "refresh_token": "refresh", "account_id": "test", "id_token": "id"}
        self.auth.write_text(json.dumps({"tokens": self.tokens}))

    def poll(self, *responses):
        output = StringIO()
        replies = [BytesIO(json.dumps(r).encode()) if isinstance(r, dict) else r for r in responses]
        with (
            patch.object(Path, "home", return_value=self.home),
            patch.object(sys, "path", [str(SCRIPTS), *sys.path]),
            patch("urllib.request.urlopen", side_effect=replies) as request,
            patch("time.sleep"),
            redirect_stdout(output),
            redirect_stderr(StringIO()),
        ):
            try:
                runpy.run_path(str(SCRIPTS / "codex-usage.py"), run_name="__main__")
            except SystemExit as error:
                self.assertEqual(error.code, 0)
        self.requests = [call.args[0] for call in request.call_args_list]
        return json.loads(output.getvalue())

    def test_transient_failure_recovers_in_one_poll(self):
        data = self.poll(URLError("offline"), USAGE)
        self.assertTrue(data["ok"])
        self.assertEqual(data["primary"], 63)
        self.assertEqual(len(self.requests), 2)

    def test_persistent_failure_returns_unavailable_without_a_percentage(self):
        data = self.poll(*[URLError("offline") for _ in range(3)])
        self.assertFalse(data["ok"])
        self.assertNotIn("primary", data)
        self.assertEqual(len(self.requests), 3)

    def test_expired_login_retries_with_the_new_token(self):
        body = BytesIO(b'{"error":{"code":"token_expired"}}')
        expired = HTTPError("https://example.invalid", 401, "expired", {}, body)
        self.addCleanup(expired.close)
        data = self.poll(expired, {"access_token": "new"}, USAGE)
        self.assertTrue(data["ok"])
        self.assertEqual(self.requests[-1].get_header("Authorization"), "Bearer new")
        tokens = json.loads(self.auth.read_text())["tokens"]
        self.assertEqual(tokens, self.tokens | {"access_token": "new"})


if __name__ == "__main__":
    unittest.main()
