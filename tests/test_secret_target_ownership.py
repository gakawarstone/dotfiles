"""sops-nix must not silently delete credentials that it does not manage."""
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "nix/home/gws/check-secret-targets.sh"


class SecretTargetTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.key = self.home / "keys.txt"
        self.key.write_text("key")
        self.secrets = self.home / ".config/sops-nix/secrets"
        self.target = self.home / ".wakatime.cfg"

    def check(self):
        return subprocess.run(["bash", str(SCRIPT), str(self.key), str(self.secrets),
                               str(self.home / "free"), str(self.target)],
                              capture_output=True).returncode

    def test_free_and_managed_targets_are_allowed(self):
        self.assertEqual(self.check(), 0)
        # The link dangles until sops-nix has decrypted the secrets after boot.
        self.target.symlink_to(self.secrets / "wakatime")
        self.assertEqual(self.check(), 0)

    def test_local_files_and_foreign_links_are_kept(self):
        self.target.write_text("local")
        self.assertNotEqual(self.check(), 0)
        self.assertEqual(self.target.read_text(), "local")
        self.target.unlink()
        self.target.symlink_to("elsewhere")
        self.assertNotEqual(self.check(), 0)

    def test_missing_key_is_allowed_only_on_a_new_machine(self):
        self.key.unlink()
        self.assertEqual(self.check(), 0)
        self.target.symlink_to(self.secrets / "wakatime")
        self.assertNotEqual(self.check(), 0)


if __name__ == "__main__":
    unittest.main()
