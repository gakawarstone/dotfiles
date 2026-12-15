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


class HerdrOwnershipTests(unittest.TestCase):
    def test_runtime_files_and_unmanaged_config_are_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            directory = root / "herdr"
            directory.mkdir()
            source = root / "source.toml"
            source.write_text("setting = true\n")
            runtime = directory / "session.json"
            runtime.write_text("session data\n")
            target = directory / "config.toml"
            script = SCRIPTS / "prepare-herdr-target.sh"

            def check():
                return subprocess.run(["bash", str(script), str(directory), str(source)], capture_output=True).returncode

            self.assertEqual(check(), 0)
            target.symlink_to(source)
            self.assertNotEqual(check(), 0)
            target.unlink()
            target.symlink_to("/nix/store/test-home-manager-files/.config/herdr/config.toml")
            self.assertEqual(check(), 0)
            self.assertEqual(runtime.read_text(), "session data\n")
            source.unlink()
            self.assertNotEqual(check(), 0)
            self.assertEqual(runtime.read_text(), "session data\n")

    def test_migrates_only_the_previous_generation_directory_link(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            checkout = root / "checkout"
            checkout.mkdir()
            source = checkout / "config.toml"
            source.write_text("setting = true\n")
            (checkout / "session.json").write_text("session data\n")
            snapshots = checkout / "session-snapshots"
            snapshots.mkdir()
            (snapshots / "saved.json").write_text("snapshot\n")
            (checkout / "herdr.sock.agent").touch()
            (checkout / ".gitignore").touch()
            old_generation = root / "old-generation-herdr"
            old_generation.symlink_to(checkout, target_is_directory=True)
            directory = root / "herdr"
            directory.symlink_to(old_generation, target_is_directory=True)

            def prepare(mode, previous):
                return subprocess.run(["bash", str(SCRIPTS / "prepare-herdr-target.sh"),
                                       str(directory), str(source), mode, str(previous)],
                                      capture_output=True)

            self.assertNotEqual(prepare("migrate", checkout).returncode, 0)
            self.assertEqual(prepare("check", old_generation).returncode, 0)
            self.assertTrue(directory.is_symlink())
            result = prepare("migrate", old_generation)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(directory.is_symlink())
            self.assertEqual((directory / "session.json").read_text(), "session data\n")
            self.assertEqual((directory / "session-snapshots/saved.json").read_text(), "snapshot\n")
            self.assertFalse((directory / "config.toml").exists())
            self.assertFalse((directory / "herdr.sock.agent").exists())
            self.assertFalse((directory / ".gitignore").exists())
            self.assertEqual((checkout / "session.json").read_text(), "session data\n")
            self.assertEqual(prepare("migrate", old_generation).returncode, 0)


if __name__ == "__main__":
    unittest.main()
