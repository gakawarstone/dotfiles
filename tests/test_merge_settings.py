"""Shared agent settings must not disturb what the agents store themselves."""
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import tomllib
import unittest


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "nix/home/gws/lib/merge-settings.py"
CODEX = ROOT / "configs/codex/shared-config.toml"
CLAUDE = ROOT / "configs/claude/shared-settings.json"

LOCAL_TOML = """\
# local note
model = "local-model"
personality = "none"

[projects."/home/user/project"]
trust_level = "trusted"

[plugins."local@market"]
enabled = false

[marketplaces.wakatime]
last_revision = "abc"
source = "https://example.com/old.git"

[hooks.state."hooks.json:session_start:0:0"]
trusted_hash = "sha256:0"

[desktop]
usePointerCursors = true
appearanceDarkChromeTheme = { accent = "#000000", fonts = {} }
"""


@unittest.skipUnless(importlib.util.find_spec("tomlkit"), "tomlkit is not installed")
class MergeSettingsTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)

    def merge(self, source, target):
        return subprocess.run([sys.executable, "-B", str(SCRIPT), str(source), str(target)],
                              capture_output=True, text=True)

    def assert_contains(self, current, declared):
        for key, value in declared.items():
            if isinstance(value, dict):
                self.assert_contains(current[key], value)
            else:
                self.assertEqual(current[key], value)

    def test_toml_keeps_local_state(self):
        target = self.home / "config.toml"
        target.write_text(LOCAL_TOML)
        target.chmod(0o640)
        self.assertEqual(self.merge(CODEX, target).returncode, 0)

        text = target.read_text()
        merged = tomllib.loads(text)
        self.assert_contains(merged, tomllib.loads(CODEX.read_text()))
        self.assertIn("# local note", text)
        self.assertEqual(merged["personality"], "none")
        self.assertEqual(merged["projects"], {"/home/user/project": {"trust_level": "trusted"}})
        self.assertEqual(merged["plugins"]["local@market"], {"enabled": False})
        self.assertEqual(merged["marketplaces"]["wakatime"]["last_revision"], "abc")
        self.assertIn("hooks.json:session_start:0:0", merged["hooks"]["state"])
        self.assertEqual(merged["desktop"]["appearanceDarkChromeTheme"]["fonts"], {})
        self.assertEqual(target.stat().st_mode & 0o777, 0o640)

    def test_json_keeps_local_state(self):
        target = self.home / "settings.json"
        local = {"hooks": {"SessionStart": [{"matcher": "*"}]}, "theme": "dark",
                 "skillOverrides": {"local": "off", "blast-radius": "off"}}
        target.write_text(json.dumps(local))
        self.assertEqual(self.merge(CLAUDE, target).returncode, 0)
        merged = json.loads(target.read_text())
        self.assert_contains(merged, json.loads(CLAUDE.read_text()))
        self.assertEqual(merged["hooks"], local["hooks"])
        self.assertEqual(merged["skillOverrides"]["local"], "off")
        self.assertEqual(merged["skillOverrides"]["blast-radius"], "user-invocable-only")

    def test_new_files_are_private_and_second_run_does_not_write(self):
        for source, name in ((CODEX, "config.toml"), (CLAUDE, "settings.json")):
            with self.subTest(name=name):
                target = self.home / "new" / name
                self.assertEqual(self.merge(source, target).returncode, 0)
                before = target.stat()
                self.assertEqual(before.st_mode & 0o777, 0o600)
                self.assertEqual(self.merge(source, target).returncode, 0)
                after = target.stat()
                self.assertEqual((before.st_ino, before.st_mtime_ns),
                                 (after.st_ino, after.st_mtime_ns))

    def test_unusable_targets_are_left_alone(self):
        broken = self.home / "settings.json"
        for content in ("{ broken", "[]"):
            broken.write_text(content)
            self.assertNotEqual(self.merge(CLAUDE, broken).returncode, 0)
            self.assertEqual(broken.read_text(), content)
        broken = self.home / "config.toml"
        broken.write_text("model = ")
        self.assertNotEqual(self.merge(CODEX, broken).returncode, 0)
        self.assertEqual(broken.read_text(), "model = ")

        real = self.home / "real.json"
        real.write_text("{}")
        link = self.home / "linked" / "settings.json"
        link.parent.mkdir()
        link.symlink_to(real)
        self.assertNotEqual(self.merge(CLAUDE, link).returncode, 0)
        self.assertTrue(link.is_symlink())
        self.assertEqual(real.read_text(), "{}")
        self.assertEqual(sorted(path.name for path in self.home.iterdir()),
                         ["config.toml", "linked", "real.json", "settings.json"])


if __name__ == "__main__":
    unittest.main()
