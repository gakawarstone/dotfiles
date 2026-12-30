"""Runs key-backup and the recovery guide in a terminal, with keys made for the test."""

import os
import pty
import re
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import termios
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / "docs/key-recovery.md"
PASSWORD = "archive password for tests"
GPG_PASSWORD = "gpg password for tests"
ENTRY_SECRET = "entry-secret-for-tests"
SOPS_SECRET = "sops-secret-for-tests"

# Replaces only the list of swap devices, because the test machine may use swap.
RUNNER = f"""
import importlib.util, os, pathlib, sys
spec = importlib.util.spec_from_file_location("k", {str(ROOT / "packages/key-backup/key-backup.py")!r})
k = importlib.util.module_from_spec(spec)
spec.loader.exec_module(k)
k.SWAPS = pathlib.Path(os.environ["TEST_SWAPS"])
sys.argv[0] = "key-backup"
k.main()
"""

ENTER = (rb"Enter passphrase[^\n]*: ", PASSWORD)
CONFIRM = (rb"Confirm passphrase: ", PASSWORD)
UNLOCK = (rb"Passphrase: ", GPG_PASSWORD)


class Terminal:
    """A program with its own controlling terminal."""

    def __init__(self, command, env, cwd=None):
        self.output = b""
        self.position = 0
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            try:
                os.chdir(cwd or env["HOME"])
                os.execvpe(command[0], command, env)
            finally:
                os._exit(127)

    def read(self, timeout):
        if not select.select([self.fd], [], [], timeout)[0]:
            return None
        try:
            data = os.read(self.fd, 65536)
        except OSError:
            data = b""
        self.output += data
        return data

    def expect(self, pattern, timeout=30):
        deadline = time.monotonic() + timeout
        while True:
            if match := re.search(pattern, self.output[self.position :]):
                self.position += match.end()
                return
            if time.monotonic() > deadline or self.read(1) == b"":
                raise AssertionError(f"no {pattern!r} in:\n{self.output.decode(errors='replace')}")

    def send(self, text):
        # age switches the echo off just after it prints the prompt.
        time.sleep(0.1)
        os.write(self.fd, text.encode() + b"\n")

    def wait(self, timeout=15):
        deadline = time.monotonic() + timeout
        while self.read(1) != b"":
            # Also fails if the program ended but left something in the terminal.
            if time.monotonic() > deadline:
                raise AssertionError(f"still running:\n{self.output.decode(errors='replace')}")
        status = os.waitpid(self.pid, 0)[1]
        os.close(self.fd)
        return os.waitstatus_to_exitcode(status), self.output.decode(errors="replace")


def call(*command, **options):
    return subprocess.run(
        [str(part) for part in command],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        **options,
    ).stdout


class KeyBackupTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # In memory and short: the socket of the GPG agent has a length limit.
        cls.base = Path(tempfile.mkdtemp(prefix="kb-", dir="/dev/shm"))
        cls.addClassCleanup(shutil.rmtree, cls.base, ignore_errors=True)
        cls.home = cls.base / "home"
        cls.no_swap = cls.base / "swaps"
        cls.no_swap.write_text("Filename Type Size Used Priority\n/dev/zram0 partition 1 0 100\n")
        cls.env = cls.environment(cls.home)
        # GPG derives the sockets of ~/.gnupg from the user, not from HOME. With a
        # running login session the test keys would reach the real agent.
        sockets = call("gpgconf", "--list-dirs", "agent-socket", env=cls.env).decode()
        if not sockets.startswith(str(cls.base)):
            raise unittest.SkipTest("would use the real GPG agent, run the Nix check instead")
        cls.addClassCleanup(cls.stop_agent, cls.env)

        age = cls.home / ".config/sops/age"
        age.mkdir(parents=True)
        call("age-keygen", "-o", age / "keys.txt")
        recipient = call("age-keygen", "-y", age / "keys.txt").decode().strip()

        gpg = ["gpg", "--batch", "--pinentry-mode", "loopback", "--passphrase"]
        for password, name in ((GPG_PASSWORD, "Main Test"), ("", "Spare Test")):
            call(*gpg, password, "--quick-gen-key", name, "default", "default", "never", env=cls.env)
        listing = call("gpg", "--batch", "--with-colons", "-K", env=cls.env).decode()
        fingerprints = re.findall(r"^fpr:+([0-9A-F]+):", listing, re.MULTILINE)
        cls.main_key, cls.spare_key = fingerprints[0], fingerprints[2]
        cls.fingerprints = set(fingerprints)
        (cls.home / f".gnupg/openpgp-revocs.d/{cls.spare_key}.rev").unlink()

        ssh = cls.home / ".ssh"
        ssh.mkdir()
        for name, password in (("id_ed25519", ""), ("protected", "ssh password"), ("old", "")):
            call("ssh-keygen", "-q", "-t", "ed25519", "-N", password, "-C", name, "-f", ssh / name)
        (ssh / "config").write_text("Host example\n")

        cls.dotfiles = cls.base / "dotfiles.git-source"
        secrets = cls.dotfiles / "nix/secrets"
        secrets.mkdir(parents=True)
        for name, kind, text in (
            ("wakatime.cfg", "binary", SOPS_SECRET),
            ("token.json", "json", f'{{"token": "{SOPS_SECRET}"}}'),
        ):
            encrypted = call(
                *("sops", "encrypt", "--age", recipient, "--input-type", kind),
                *("--output-type", kind, "/dev/stdin"),
                input=text.encode(),
            )
            (secrets / name).write_bytes(encrypted)
        cls.commit(cls.dotfiles)

        cls.store = cls.home / ".password-store"
        cls.store.mkdir()
        (cls.store / ".gpg-id").write_text("Main\n")
        cls.encrypt(cls.store / "github.gpg", cls.main_key)
        (cls.store / "mail").mkdir()
        cls.encrypt(cls.store / "mail/home page.gpg", cls.main_key)
        cls.commit(cls.store)

        cls.archive = cls.base / "usb/keys.age"
        cls.archive.parent.mkdir()
        status, text = cls.create(cls.archive.parent)
        assert status == 0, text
        cls.created = text

    @classmethod
    def environment(cls, home):
        runtime = home / "run"
        runtime.mkdir(parents=True, mode=0o700)
        gnupg = home / ".gnupg"
        gnupg.mkdir(mode=0o700)
        (gnupg / "gpg-agent.conf").write_text(
            f"pinentry-program {shutil.which('pinentry-tty')}\n"
        )
        return {
            "PATH": os.environ["PATH"],
            "HOME": str(home),
            "TERM": "dumb",
            "XDG_RUNTIME_DIR": str(runtime),
            "KEY_BACKUP_GUIDE": str(GUIDE),
            "TEST_SWAPS": str(cls.no_swap),
            "GIT_CONFIG_GLOBAL": str(home / ".gitconfig"),
        }

    @staticmethod
    def stop_agent(env):
        for action in ("--kill", "--remove-socketdir"):
            arguments = ["all"] if action == "--kill" else []
            subprocess.run(["gpgconf", action, *arguments], env=env, capture_output=True)

    @classmethod
    def encrypt(cls, path, key):
        command = ["gpg", "--batch", "--trust-model", "always", "-r", key, "-o", path, "-e"]
        call(*command, env=cls.env, input=ENTRY_SECRET.encode())

    @staticmethod
    def commit(directory):
        git = ["git", "-C", directory, "-c", "user.name=t", "-c", "user.email=t@example.invalid"]
        call(*git, "init", "-q", "-b", "master")
        call(*git, "add", ".")
        call(*git, "-c", "commit.gpgsign=false", "commit", "-qm", "test")

    @classmethod
    def start(cls, *arguments, env=None):
        command = [sys.executable, "-B", "-c", RUNNER, *map(str, arguments)]
        return Terminal(command, env or cls.env)

    @classmethod
    def create(cls, *arguments):
        cls.stop_agent(cls.env)  # Forgets the GPG password.
        terminal = cls.start("create", *arguments)
        # GPG asks for the main key and its subkey, or once if it remembers the password.
        while True:
            terminal.expect(rb"Passphrase: |Enter passphrase[^\n]*: ")
            if terminal.output[: terminal.position].endswith(b"Passphrase: "):
                terminal.send(GPG_PASSWORD)
            else:
                break
        terminal.send(PASSWORD)
        terminal.expect(CONFIRM[0])
        terminal.send(PASSWORD)
        return terminal.wait()

    def verify(self, *arguments, answers=(ENTER, UNLOCK), env=None, dotfiles=None, archive=None):
        dotfiles = dotfiles or self.dotfiles
        arguments = [archive or self.archive, "--dotfiles", dotfiles, *arguments]
        terminal = self.start("verify", *arguments, env=env)
        for pattern, answer in answers:
            terminal.expect(pattern)
            terminal.send(answer)
        return terminal.wait()

    def assert_clean(self, *directories):
        for directory in (self.home / "run", self.archive.parent, *directories):
            leftovers = [path.name for path in directory.iterdir()]
            leftovers = [name for name in leftovers if name not in ("keys.age", "key-recovery.txt")]
            self.assertEqual(leftovers, [])

    def assert_no_secrets(self, text):
        key = (self.home / ".config/sops/age/keys.txt").read_text().splitlines()[-1]
        for secret in (PASSWORD, GPG_PASSWORD, ENTRY_SECRET, SOPS_SECRET, key, "PRIVATE KEY"):
            self.assertNotIn(secret, text)

    def directory(self):
        path = Path(tempfile.mkdtemp(dir=self.base))
        self.addCleanup(shutil.rmtree, path, ignore_errors=True)
        return path

    # create

    def test_create_reports_keys_without_their_content(self):
        self.assertIn(self.main_key, self.created)
        self.assertIn(f"{self.spare_key} has no revocation certificate", self.created)
        for name in ("id_ed25519", "protected", "old"):
            self.assertRegex(self.created, rf"SSH   SHA256:\S+ {name}")
        self.assert_no_secrets(self.created)
        self.assertEqual(self.archive.stat().st_mode & 0o777, 0o600)
        self.assertEqual((self.archive.parent / "key-recovery.txt").read_text(), GUIDE.read_text())
        self.assert_clean()

    def test_create_leaves_out_an_ssh_key(self):
        target = self.directory()
        status, text = self.create(target, "--exclude-ssh", "old")
        self.assertEqual(status, 0, text)
        status, text = self.verify(archive=target / "keys.age")
        self.assertEqual(status, 0, text)
        self.assertIn("the SSH key old on this computer is not in the archive", text)

    def test_create_refuses_git_repositories(self):
        for repository in (self.dotfiles, self.dotfiles / ".git", self.store):
            target = repository / "keys.age"
            status, text = self.start("create", target).wait()
            self.assertEqual(status, 1, text)
            self.assertIn("inside the Git repository", text)
            self.assertFalse(target.exists())
        # A worktree has a .git file, and a link can lead into a repository.
        worktree = self.directory()
        (worktree / ".git").write_text("gitdir: /nowhere\n")
        link = self.directory() / "link"
        link.symlink_to(self.store)
        for target in (worktree, link):
            status, text = self.start("create", target).wait()
            self.assertEqual(status, 1, text)
            self.assertIn("inside the Git repository", text)

    def test_create_keeps_an_existing_archive(self):
        before = self.archive.read_bytes()
        terminal = self.start("create", self.archive)
        terminal.expect(rb"will be replaced\. Type yes to continue: ")
        terminal.send("y")
        status, text = terminal.wait()
        self.assertEqual(status, 1)
        self.assertIn("nothing was written", text)
        self.assertEqual(self.archive.read_bytes(), before)

    def test_create_with_different_passwords_writes_nothing(self):
        target = self.directory()
        terminal = self.start("create", target)
        self.answer_gpg(terminal)
        terminal.send(PASSWORD)
        terminal.expect(CONFIRM[0])
        terminal.send("something else")
        status, text = terminal.wait()
        self.assertEqual(status, 1, text)
        self.assertFalse((target / "keys.age").exists())
        self.assert_clean(target)

    def answer_gpg(self, terminal):
        while True:
            terminal.expect(rb"Passphrase: |Enter passphrase[^\n]*: ")
            if not terminal.output[: terminal.position].endswith(b"Passphrase: "):
                return
            terminal.send(GPG_PASSWORD)

    def test_create_interrupted_while_replacing(self):
        target = self.directory() / "keys.age"
        target.write_text("old archive")
        for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            terminal = self.start("create", target)
            terminal.expect(rb"Type yes to continue: ")
            terminal.send("yes")
            self.answer_gpg(terminal)
            os.kill(terminal.pid, number)
            status, text = terminal.wait()
            self.assertEqual(status, 128 + number, text)
            self.assertEqual(target.read_text(), "old archive")
            self.assert_clean(target.parent)

    def test_ctrl_c_restores_the_terminal(self):
        for command in ("create", "verify"):
            target = self.directory() if command == "create" else self.archive
            terminal = self.start(command, target)
            if command == "create":
                self.answer_gpg(terminal)
            else:
                terminal.expect(ENTER[0])
            time.sleep(0.1)
            self.assertFalse(termios.tcgetattr(terminal.fd)[3] & termios.ECHO)
            os.write(terminal.fd, b"\x03")
            terminal.expect(rb"Interrupted")
            self.assertTrue(termios.tcgetattr(terminal.fd)[3] & termios.ECHO)
            status, text = terminal.wait()
            self.assertEqual(status, 128 + signal.SIGINT, text)
        self.assert_clean()

    def test_create_interrupted_while_gpg_asks(self):
        target = self.directory()
        self.stop_agent(self.env)
        terminal = self.start("create", target)
        terminal.expect(UNLOCK[0])
        os.kill(terminal.pid, signal.SIGTERM)
        status, text = terminal.wait()
        self.assertEqual(status, 128 + signal.SIGTERM, text)
        self.assert_clean(target)

    def test_swap_on_a_disk_is_refused(self):
        swaps = self.directory() / "swaps"
        swaps.write_text("Filename Type Size Used Priority\n/dev/sda2 partition 1 0 -2\n")
        for command in ("create", "verify"):
            env = self.env | {"TEST_SWAPS": str(swaps)}
            status, text = self.start(command, self.directory(), env=env).wait()
            self.assertEqual(status, 1, text)
            self.assertIn("swap is active on /dev/sda2", text)

    def test_needs_a_terminal(self):
        command = [sys.executable, "-B", "-c", RUNNER, "create", str(self.directory())]
        result = subprocess.run(command, env=self.env, stdin=subprocess.DEVNULL, capture_output=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn(b"needs a terminal", result.stderr)

    # verify

    def test_verify_opens_everything_and_leaves_the_real_keys_alone(self):
        def state():
            files = [path for path in (self.home / ".gnupg").rglob("*") if path.is_file()]
            return {path: path.read_bytes() for path in files if path.suffix != ".lock"}

        before = state()
        status, text = self.verify()
        self.assertEqual(status, 0, text)
        self.assertIn("opened all 2 secrets", text)
        self.assertIn("2 of 2 entries", text)
        self.assertRegex(text, r"protected has its own password")
        self.assertIn("The archive works.", text)
        self.assert_no_secrets(text)
        self.assertEqual(state(), before)
        self.assert_clean()

    def test_verify_opens_the_chosen_entry(self):
        status, text = self.verify("--entry", "mail/home page")
        self.assertEqual(status, 0, text)
        self.assertIn("opens mail/home page", text)
        status, text = self.verify("--entry", "missing", answers=(ENTER,))
        self.assertEqual(status, 1, text)
        self.assert_clean()

    def test_verify_with_a_wrong_password(self):
        status, text = self.verify(answers=((ENTER[0], "wrong"),))
        self.assertEqual(status, 1, text)
        self.assertNotIn("The archive works.", text)
        self.assert_clean()

    def test_verify_a_damaged_archive(self):
        damaged = self.directory() / "keys.age"
        content = bytearray(self.archive.read_bytes())
        content[-100] ^= 1
        damaged.write_bytes(content)
        status, text = self.verify(archive=damaged, answers=(ENTER,))
        self.assertEqual(status, 1, text)
        self.assertNotIn("The archive works.", text)
        self.assert_clean()

    def test_verify_does_not_use_the_keys_of_this_computer(self):
        """A secret and an entry for a key outside the archive must not open."""
        other = self.directory()
        call("age-keygen", "-o", other / "key.txt")
        recipient = call("age-keygen", "-y", other / "key.txt").decode().strip()
        (other / "nix/secrets").mkdir(parents=True)
        secret = call("sops", "encrypt", "--age", recipient, "--input-type", "json",
                      "--output-type", "json", "/dev/stdin", input=b'{"a": "b"}')
        (other / "nix/secrets/foreign.json").write_bytes(secret)
        env = self.env | {"SOPS_AGE_KEY_FILE": str(other / "key.txt")}
        status, text = self.verify(dotfiles=other, env=env, answers=(ENTER,))
        self.assertEqual(status, 1, text)
        self.assertIn("does not open foreign.json", text)
        self.assert_clean()

    def test_verify_notices_new_keys(self):
        home = self.directory()
        env = self.environment(home)
        self.addCleanup(self.stop_agent, env)
        call("gpg", "--batch", "--passphrase", "", "--quick-gen-key", "New", env=env)
        status, text = self.verify("--store", self.store, env=env, answers=(ENTER,))
        self.assertEqual(status, 1, text)
        self.assertRegex(text, "the archive has no GPG key .* Create a new archive")

        age = home / ".config/sops/age"
        age.mkdir(parents=True)
        call("age-keygen", "-o", age / "keys.txt")
        status, text = self.verify("--store", self.store, env=env, answers=(ENTER,))
        self.assertEqual(status, 1, text)
        self.assertIn("SOPS key on this computer is not in the archive", text)

    def test_verify_names_entries_for_lost_keys(self):
        home = self.directory()
        env = self.environment(home)
        self.addCleanup(self.stop_agent, env)
        call("gpg", "--batch", "--passphrase", "", "--quick-gen-key", "Lost", env=env)
        store = self.directory() / "store"
        shutil.copytree(self.store, store)
        call("gpg", "--batch", "-r", "Lost", "-o", store / "lost.gpg", "-e", env=env, input=b"x")
        status, text = self.verify("--store", store)
        self.assertEqual(status, 0, text)
        self.assertIn("no archived key opens these entries: lost", text)
        self.assertIn("2 of 3 entries", text)

    def test_verify_interrupted(self):
        for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            terminal = self.start("verify", self.archive, "--dotfiles", self.dotfiles)
            terminal.expect(ENTER[0])
            terminal.send(PASSWORD)
            terminal.expect(UNLOCK[0])
            # The keys are unpacked now.
            self.assertEqual(len(list((self.home / "run").iterdir())), 1)
            os.kill(terminal.pid, number)
            os.kill(terminal.pid, number)
            status, text = terminal.wait()
            self.assertEqual(status, 128 + number, text)
            self.assert_clean()

    # The recovery guide

    def test_guide_restores_an_empty_home(self):
        """Runs the shell blocks of the guide. Only paths and Git servers differ."""
        home = self.directory()
        env = self.environment(home)
        self.addCleanup(self.stop_agent, env)
        # Git takes the repositories from the test instead of GitHub.
        for local, remote in (
            (self.dotfiles, "https://github.com/gakawarstone/dotfiles.git"),
            (self.store, "git@github.com:gakawarstone/.password-store.git"),
        ):
            call("git", "config", "--global", f"url.{local}.insteadOf", remote, env=env, cwd=home)

        section = GUIDE.read_text().split("## Восстановление на чистом компьютере")[1]
        section = section.split("\n## ")[0]
        blocks = re.findall(r"```sh\n(.*?)```", section, re.DOTALL)
        self.assertEqual(len(blocks), 5)
        unpacked = self.directory() / "keys"
        script = "set -eo pipefail\n" + "".join(blocks[:-1])
        script += 'find /dev/shm/keys "$HOME"/.[!.]* -type f -perm /077 ' \
            '-not -path "*/.password-store/*" -not -name .gitconfig ' \
            '-not -name gpg-agent.conf -not -name "*.lock"\n'
        script += blocks[-1]
        script = script.replace("/run/media/usb/keys.age", str(self.archive))
        script = script.replace("/dev/shm/keys", str(unpacked))
        terminal = Terminal(["bash", "-c", script], env)
        for pattern, answer in (ENTER, UNLOCK):
            terminal.expect(pattern)
            terminal.send(answer)
        status, text = terminal.wait()
        self.assertEqual(status, 0, text)
        self.assertIn("SOPS works", text)
        self.assertIn("pass works", text)
        self.assertFalse(unpacked.exists())

        restored = call("gpg", "--batch", "--with-colons", "-K", env=env).decode()
        self.assertEqual(set(re.findall(r"^fpr:+([0-9A-F]+):", restored, re.MULTILINE)),
                         self.fingerprints)
        self.assertTrue((home / f".gnupg/openpgp-revocs.d/{self.main_key}.rev").is_file())
        # Trust is back, so a new entry can be written.
        call("pass", "insert", "--multiline", "new", env=env, input=b"x")
        for name in ("id_ed25519", "protected", "old"):
            for file in (name, f"{name}.pub"):
                self.assertEqual((home / ".ssh" / file).read_bytes(),
                                 (self.home / ".ssh" / file).read_bytes())


if __name__ == "__main__":
    unittest.main()
