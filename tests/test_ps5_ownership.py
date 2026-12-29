"""Home Manager may take over PS5 links into the checkout, but no other files."""
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "nix/home/gws/check-ps5-targets.sh"
SOURCES = {
    ".local/bin/ps5-game": "bins/ps5-game",
    ".local/share/gta-vi-ps5/launch.py": "configs/ps5-pro/.local/share/gta-vi-ps5/launch.py",
    ".local/share/applications/gta-vi-ps5.desktop":
        "configs/ps5-pro/.local/share/applications/gta-vi-ps5.desktop",
}


class Ps5OwnershipTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        for source in SOURCES.values():
            path = self.home / "dotfiles" / source
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("repository")
            path.chmod(0o755)

    def check(self):
        return subprocess.run(["bash", str(SCRIPT), str(self.home), *SOURCES],
                              capture_output=True).returncode

    def test_free_managed_and_checkout_links_are_accepted(self):
        self.assertEqual(self.check(), 0)
        for name, source in SOURCES.items():
            path = self.home / name
            path.parent.mkdir(parents=True, exist_ok=True)
            for target in (self.home / "dotfiles" / source, f"/nix/store/test-home-manager-files/{name}"):
                with self.subTest(name=name, target=target):
                    path.symlink_to(target)
                    self.assertEqual(self.check(), 0)
                    path.unlink()

    def test_other_files_and_links_are_rejected_and_kept(self):
        for name in SOURCES:
            path = self.home / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with self.subTest(name=name):
                # Even with the same contents, Home Manager would not manage the file.
                path.write_text("repository")
                self.assertNotEqual(self.check(), 0)
                self.assertEqual(path.read_text(), "repository")
                path.unlink()
                path.symlink_to("/somewhere/else")
                self.assertNotEqual(self.check(), 0)
                self.assertTrue(path.is_symlink())
                path.unlink()

    def test_linked_parent_directory_is_rejected(self):
        real = self.home / "real"
        real.mkdir()
        (self.home / ".local/share").mkdir(parents=True)
        (self.home / ".local/share/gta-vi-ps5").symlink_to(real)
        self.assertNotEqual(self.check(), 0)

    def test_missing_or_not_executable_source_is_rejected(self):
        launcher = self.home / "dotfiles/bins/ps5-game"
        launcher.chmod(0o644)
        self.assertNotEqual(self.check(), 0)
        launcher.unlink()
        self.assertNotEqual(self.check(), 0)


if __name__ == "__main__":
    unittest.main()
