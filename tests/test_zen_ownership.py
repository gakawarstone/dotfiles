"""Test Zen settings against disposable browser profiles."""
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
INSTALLER = ROOT / 'configs/zen/install.sh'


class ZenOwnershipTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.profile = 'test profile (release)'
        self.zen = self.home / '.zen'
        self.directory = self.zen / self.profile
        self.source = self.home / 'dotfiles/configs/zen'
        self.source.mkdir(parents=True)
        (self.source / 'user.js').write_text('user preference\n')
        (self.source / 'userChrome.css').write_text('/* style */\n')

    def install(self):
        return subprocess.run(['bash', str(INSTALLER), '--home-manager', str(self.home)],
                              capture_output=True, text=True)

    def create_profile(self):
        self.directory.mkdir(parents=True)
        (self.zen / 'profiles.ini').write_text('[InstallTest]\nDefault=' + self.profile + '\n')

    def assert_links(self, profile):
        self.assertEqual((profile / 'user.js').readlink(), self.source / 'user.js')
        self.assertEqual((profile / 'chrome/userChrome.css').readlink(), self.source / 'userChrome.css')

    def test_defers_setup_until_zen_creates_a_profile(self):
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('no profile yet', result.stdout)
        self.assertFalse(self.zen.exists())

        self.create_profile()
        for _ in range(2):
            result = self.install()
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assert_links(self.directory)

        new_profile = self.zen / 'new default'
        new_profile.mkdir()
        (self.zen / 'profiles.ini').write_text('[InstallTest]\nDefault=new default\n')
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_links(new_profile)
        self.assert_links(self.directory)

    def test_reads_flatpak_profile_default_flag_before_path(self):
        zen = self.home / '.var/app/app.zen_browser.zen/.zen'
        profile = zen / self.profile
        profile.mkdir(parents=True)
        (zen / 'profiles.ini').write_bytes(
            f'[Profile0]\r\nDefault=1\r\nIsRelative=1\r\nPath={self.profile}\r\n'.encode()
        )
        result = self.install()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_links(profile)

    def test_refuses_ambiguous_defaults_without_writing(self):
        self.create_profile()
        with (self.zen / 'profiles.ini').open('a') as ini:
            ini.write('[InstallOther]\nDefault=other\n')
        self.assertNotEqual(self.install().returncode, 0)
        self.assertEqual(list(self.directory.iterdir()), [])

    def test_preserves_unmanaged_files_and_dangling_links(self):
        self.create_profile()
        chrome = self.directory / 'chrome'
        chrome.mkdir()
        target = chrome / 'userChrome.css'
        target.write_text('local style\n')
        self.assertNotEqual(self.install().returncode, 0)
        self.assertEqual(target.read_text(), 'local style\n')
        self.assertFalse((self.directory / 'user.js').exists())

        target.unlink()
        target.symlink_to('missing.css')
        self.assertNotEqual(self.install().returncode, 0)
        self.assertEqual(target.readlink(), Path('missing.css'))
        self.assertFalse((self.directory / 'user.js').exists())

    def test_rejects_linked_chrome_and_missing_source(self):
        self.create_profile()
        chrome = self.directory / 'chrome'
        chrome.symlink_to(self.source, target_is_directory=True)
        self.assertNotEqual(self.install().returncode, 0)
        chrome.unlink()
        (self.source / 'userChrome.css').unlink()
        self.assertNotEqual(self.install().returncode, 0)
        self.assertEqual(list(self.directory.iterdir()), [])


if __name__ == '__main__':
    unittest.main()
