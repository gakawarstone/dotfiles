"""Exercise the Zen policy installer inside a disposable filesystem tree."""
from pathlib import Path
import json
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
INSTALLER = ROOT / "scripts/install_zen_policy.sh"
POLICY = ROOT / "configs/zen/policies.json"


class ZenPolicyTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.source = self.root / "managed.json"
        self.source.write_text('{"policies": {}}\n')
        self.target = self.root / "etc/zen/policies/policies.json"

    def install(self):
        env = dict(os.environ, ZEN_POLICY_TEST_ROOT=str(self.root))
        return subprocess.run(["bash", str(INSTALLER), str(self.source)], env=env, capture_output=True).returncode

    def test_installs_idempotently(self):
        for _ in range(2):
            self.assertEqual(self.install(), 0)
            self.assertEqual(os.readlink(self.target), str(self.source))

    def test_preserves_existing_policy_and_dangling_link(self):
        self.target.parent.mkdir(parents=True)
        self.target.write_text("local policy\n")
        self.assertNotEqual(self.install(), 0)
        self.assertEqual(self.target.read_text(), "local policy\n")
        self.target.unlink()
        self.target.symlink_to("missing-local-policy")
        self.assertNotEqual(self.install(), 0)
        self.assertEqual(os.readlink(self.target), "missing-local-policy")

    def test_rejects_missing_source_and_linked_directory(self):
        self.source.unlink()
        self.assertNotEqual(self.install(), 0)
        self.source.write_text("{}")
        other = self.root / "other"
        other.mkdir()
        (self.root / "etc").mkdir()
        (self.root / "etc/zen").symlink_to(other, target_is_directory=True)
        self.assertNotEqual(self.install(), 0)
        self.assertEqual(list(other.iterdir()), [])

    def test_policy_leaves_extensions_under_user_control(self):
        policies = json.loads(POLICY.read_text())["policies"]
        # ExtensionSettings blocks removal even with normal_installed.
        self.assertNotIn("ExtensionSettings", policies)
        self.assertEqual(list(policies["Extensions"]), ["Install"])
        self.assertNotIn("PreventInstalls", policies["SearchEngines"])


if __name__ == "__main__":
    unittest.main()
