"""Protect existing mutable configs when Home Manager takes ownership."""
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPTS = Path(__file__).resolve().parents[1] / "nix/home/gws"
CONFIGS = (
    ("hypr", ("hyprland.lua",)),
    ("quickshell", ("shell.qml",)),
)


class MutableDirectoryOwnershipTests(unittest.TestCase):
    def test_existing_checkout_is_preserved_and_managed_link_allowed(self):
        for name, files in CONFIGS:
            with self.subTest(name=name), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                source = root / "checkout"
                source.mkdir()
                for file in files:
                    (source / file).write_text("local content\n")
                target = root / name
                script = SCRIPTS / f"check-{'hyprland' if name == 'hypr' else name}-target.sh"

                def check():
                    return subprocess.run(["bash", str(script), str(target), str(source)], capture_output=True).returncode

                self.assertEqual(check(), 0)
                target.symlink_to(source, target_is_directory=True)
                self.assertNotEqual(check(), 0)
                self.assertEqual((source / files[0]).read_text(), "local content\n")
                target.unlink()
                target.mkdir()
                self.assertNotEqual(check(), 0)
                target.rmdir()
                target.symlink_to(f"/nix/store/test-home-manager-files/.config/{name}")
                self.assertEqual(check(), 0)
                (source / files[-1]).unlink()
                self.assertNotEqual(check(), 0)


class FootOwnershipTests(unittest.TestCase):
    def test_accepts_managed_entries_without_a_checkout_theme(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "checkout"
            source.mkdir()
            theme = source / "theme.ini"
            target = root / "foot"
            script = SCRIPTS / "check-foot-target.sh"

            def check():
                return subprocess.run(["bash", str(script), str(target), str(source)], capture_output=True).returncode

            self.assertEqual(check(), 0)
            target.symlink_to(source, target_is_directory=True)
            self.assertNotEqual(check(), 0)
            target.unlink()
            target.write_text("regular file")
            self.assertNotEqual(check(), 0)
            target.unlink()
            target.mkdir()
            self.assertEqual(check(), 0)
            (target / "foot.ini").symlink_to("/nix/store/test-home-manager-files/.config/foot/foot.ini")
            self.assertEqual(check(), 0)
            (target / "foot.ini").unlink()
            (target / "theme.ini").symlink_to(theme)
            self.assertEqual(check(), 0)
            (target / "foot.ini").symlink_to("/nix/store/test-home-manager-files/.config/foot/foot.ini")
            self.assertEqual(check(), 0)
            (target / "theme.ini").unlink()
            (target / "theme.ini").write_text("# local theme\n")
            self.assertNotEqual(check(), 0)
            self.assertEqual((target / "theme.ini").read_text(), "# local theme\n")


if __name__ == "__main__":
    unittest.main()
