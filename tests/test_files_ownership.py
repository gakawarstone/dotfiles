"""Home Manager must not silently adopt Stow files or write through directory links."""
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "nix/home/gws/lib/check-files.sh"


class ProtectedFileTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)

    def check(self, *paths):
        return subprocess.run(["bash", str(SCRIPT), str(self.home), *paths],
                              capture_output=True).returncode

    def test_free_and_managed_targets_only(self):
        for name in (".codex/AGENTS.md", ".config/bat/config", ".config/lazygit/config.yml",
                     ".config/zathura/zathurarc", ".config/mimeapps.list", ".local/bin/stay",
                     ".config/opencode/plugins/wakatime.js", ".config/gtk-4.0/gtk.css"):
            with self.subTest(name=name):
                path = self.home / name
                path.parent.mkdir(parents=True, exist_ok=True)
                self.assertEqual(self.check(name), 0)
                path.write_text("local")
                self.assertNotEqual(self.check(name), 0)
                self.assertEqual(path.read_text(), "local")
                path.unlink()
                for target in ("missing", "/nix/store/test-home-manager-files/other"):
                    path.symlink_to(target)
                    self.assertNotEqual(self.check(name), 0)
                    path.unlink()
                path.symlink_to(f"/nix/store/test-home-manager-files/{name}")
                self.assertEqual(self.check(name), 0)

    def test_folded_directories_at_any_level_are_rejected(self):
        name = ".config/opencode/plugins/wakatime.js"
        checkout = self.home / "checkout"
        checkout.mkdir()
        (checkout / "wakatime.js").write_text("local plugin")
        for parent in (self.home / ".config", self.home / ".config/opencode",
                       self.home / ".config/opencode/plugins"):
            parent.symlink_to(checkout)
            self.assertNotEqual(self.check(name), 0)
            parent.unlink()
            parent.mkdir()
        self.assertEqual((checkout / "wakatime.js").read_text(), "local plugin")

    def test_checks_every_requested_file_and_ignores_unrelated_files(self):
        plugin = ".config/opencode/plugins/local.js"
        path = self.home / plugin
        path.parent.mkdir(parents=True)
        path.write_text("local")
        self.assertEqual(self.check(".config/opencode/opencode.json"), 0)
        self.assertNotEqual(self.check(".config/opencode/opencode.json", plugin), 0)
        self.assertEqual(path.read_text(), "local")

    def test_identical_stow_link_is_rejected(self):
        source = self.home / "checkout"
        source.write_text("git: {}")
        name = ".config/lazygit/config.yml"
        target = self.home / name
        target.parent.mkdir(parents=True)
        target.symlink_to(source)
        self.assertNotEqual(self.check(name), 0)
        self.assertEqual(target.read_text(), "git: {}")


if __name__ == "__main__":
    unittest.main()
