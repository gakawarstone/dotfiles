"""Saves the SOPS, GPG and SSH keys in one archive and checks such an archive.

The archive is a tar file encrypted by age with a password. Only age reads the
password, from the terminal. See docs/key-recovery.md.
"""

import argparse
import contextlib
import io
import os
import re
import resource
import secrets
import shutil
import signal
import subprocess
import sys
import tarfile
import termios
import time
from pathlib import Path

SWAPS = Path("/proc/swaps")
AGE_HEADER = b"age-encryption.org/v1\n"
GUIDE = os.environ.get("KEY_BACKUP_GUIDE")
GUIDE_NAME = "key-recovery.txt"
ARCHIVE_NAME = "keys.age"


class Failure(Exception):
    pass


class Interrupted(BaseException):
    pass


def warn(message):
    print(f"Warning: {message}", file=sys.stderr)


def stop_users(gnupg_home):
    """Ends the agent and also pass, gpg and pinentry, which outlive an interrupted
    check and would keep reading from the terminal."""
    variable = f"GNUPGHOME={gnupg_home}".encode()
    for process in Path("/proc").glob("[0-9]*"):
        with contextlib.suppress(OSError):
            if variable in (process / "environ").read_bytes().split(b"\0"):
                os.kill(int(process.name), signal.SIGKILL)


class Cleanup:
    """Undoes everything that must not outlive the program. Safe to run twice."""

    def __init__(self):
        self.paths = []
        self.gnupg_homes = []
        self.terminal = None

    def save_terminal(self):
        # age turns the echo off and does not restore it when a signal ends it.
        self.terminal = termios.tcgetattr(sys.stdin)

    def run(self):
        for home in self.gnupg_homes:
            stop_users(home)
            subprocess.run(
                ["gpgconf", "--homedir", home, "--remove-socketdir"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        failed = []
        for path in self.paths:
            if path.is_dir():
                shutil.rmtree(path, ignore_errors=True)
            else:
                with contextlib.suppress(OSError):
                    path.unlink(missing_ok=True)
            if path.exists():
                failed.append(path)
        if self.terminal:
            with contextlib.suppress(termios.error):
                termios.tcsetattr(sys.stdin, termios.TCSANOW, self.terminal)
        for path in failed:
            warn(f"could not delete {path}. Delete it yourself")


cleanup = Cleanup()


def interrupt(number, _frame):
    # The cleanup must not be interrupted by a second signal.
    for other in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(other, signal.SIG_IGN)
    raise Interrupted(number)


def run(command, **options):
    options.setdefault("stdout", subprocess.PIPE)
    return subprocess.run([str(part) for part in command], **options)


def output(command, **options):
    result = run(command, **options)
    if result.returncode:
        raise Failure(f"{command[0]} failed with exit code {result.returncode}")
    return result.stdout


def confirm(question):
    return input(f"{question} Type yes to continue: ").strip() == "yes"


# Checks before any secret is read


def check_swap():
    """zram stays in memory. Any other swap could write the keys to a disk."""
    devices = [line.split()[0] for line in SWAPS.read_text().splitlines()[1:]]
    devices = [device for device in devices if not device.startswith("/dev/zram")]
    if devices:
        raise Failure(
            f"swap is active on {', '.join(devices)} and the keys could reach the disk.\n"
            "Run `sudo swapoff -a`, repeat the command, then run `sudo swapon -a`."
        )


def is_git_repository(path):
    marker = path / ".git"
    # .git is a file in worktrees and submodules. An empty directory means nothing.
    if marker.is_file() or (marker / "HEAD").exists():
        return True
    return (path / "HEAD").is_file() and (path / "objects").is_dir() and (path / "refs").is_dir()


def archive_target(argument):
    path = Path(argument).expanduser().resolve()
    if path.is_dir():
        path = path / ARCHIVE_NAME
        if path.is_symlink():
            path = path.resolve()
    if not path.parent.is_dir():
        raise Failure(f"{path.parent} does not exist")
    if path.exists() and not path.is_file():
        raise Failure(f"{path} is not a regular file")
    for parent in path.parents:
        if is_git_repository(parent):
            raise Failure(f"{path} is inside the Git repository {parent}. Choose another place")
    return path


def memory_directory():
    """Returns a new directory in tmpfs that only this user can open."""
    for parent in (os.environ.get("XDG_RUNTIME_DIR"), "/dev/shm"):
        if not parent or not os.access(parent, os.W_OK):
            continue
        kind = run(["stat", "-f", "-c", "%T", parent]).stdout.decode().strip()
        if kind in ("tmpfs", "ramfs"):
            path = Path(parent) / f"key-backup.{secrets.token_hex(8)}"
            cleanup.paths.append(path)
            path.mkdir(mode=0o700)
            return path
    raise Failure("found no writable directory in memory")


# Keys


def age_recipients(path):
    return set(output(["age-keygen", "-y", path]).decode().split())


def live_age_key():
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    return config / "sops/age/keys.txt"


def live_gnupg_home():
    return Path(os.environ.get("GNUPGHOME") or Path.home() / ".gnupg")


class GpgKeys:
    """The primary and subkeys whose secret part is present."""

    def __init__(self, listing):
        self.names = {}  # primary fingerprint -> first user ID
        self.fingerprints = set()
        self.stubs = set()
        primary = secret = None
        for line in listing.decode(errors="replace").splitlines():
            fields = line.split(":")
            if fields[0] in ("sec", "ssb"):
                # Field 15 is # for a missing secret part and a serial number for a card.
                secret = fields[14] in ("", "+")
                if fields[0] == "sec":
                    primary = None
            elif fields[0] in ("pub", "sub"):
                secret = None
            elif fields[0] == "fpr" and secret is not None:
                (self.fingerprints if secret else self.stubs).add(fields[9])
                if primary is None:
                    primary = fields[9]
                    self.names[primary] = ""
            elif fields[0] == "uid" and primary and not self.names[primary]:
                self.names[primary] = re.sub(
                    r"\\x([0-9a-f]{2})", lambda m: chr(int(m[1], 16)), fields[9]
                )


def gpg_secret_keys(env=None):
    return GpgKeys(output(["gpg", "--batch", "--with-colons", "--list-secret-keys"], env=env))


def ssh_private_keys(directory):
    if not directory.is_dir():
        return []
    keys = []
    for path in sorted(directory.iterdir()):
        if path.is_file():
            with path.open("rb") as file:
                if re.match(rb"-----BEGIN [A-Z ]*PRIVATE KEY-----", file.readline(100)):
                    keys.append(path)
    return keys


def ssh_fingerprint(path):
    """Returns the fingerprint and whether the private part could be read.

    A key with its own password only shows the fingerprint."""
    quiet = {"stderr": subprocess.DEVNULL}
    public = run(["ssh-keygen", "-y", "-P", "", "-f", path], **quiet)
    if public.returncode == 0:
        listing = run(["ssh-keygen", "-lf", "-"], input=public.stdout, **quiet)
    else:
        listing = run(["ssh-keygen", "-lf", path], **quiet)
    fields = listing.stdout.decode().split()
    return (fields[1] if len(fields) > 1 else None), public.returncode == 0


# create


def collect(excluded_ssh):
    files = {}

    age_key = live_age_key()
    if not age_key.is_file():
        raise Failure(f"{age_key} does not exist")
    for recipient in sorted(age_recipients(age_key)):
        print(f"SOPS  {recipient}")
    files["sops/age/keys.txt"] = age_key.read_bytes()

    live = gpg_secret_keys()
    if not live.fingerprints:
        raise Failure("GPG has no secret keys")
    if live.stubs:
        warn(f"GPG has no secret part for {', '.join(sorted(live.stubs))}")
    print("GPG may ask for the password of each key now.", flush=True)
    files["gnupg/secret-keys.asc"] = output(["gpg", "--armor", "--export-secret-keys"])
    exported = GpgKeys(
        output(
            ["gpg", "--batch", "--with-colons", "--show-keys"],
            input=files["gnupg/secret-keys.asc"],
        )
    )
    if missing := live.fingerprints - exported.fingerprints:
        raise Failure(f"GPG did not export {', '.join(sorted(missing))}")
    files["gnupg/ownertrust.txt"] = output(["gpg", "--batch", "--export-ownertrust"])
    revocations = live_gnupg_home() / "openpgp-revocs.d"
    for fingerprint, name in live.names.items():
        print(f"GPG   {fingerprint} {name}")
        certificate = revocations / f"{fingerprint}.rev"
        if certificate.is_file():
            files[f"gnupg/openpgp-revocs.d/{certificate.name}"] = certificate.read_bytes()
        else:
            warn(f"the GPG key {fingerprint} has no revocation certificate")

    directory = Path.home() / ".ssh"
    keys = ssh_private_keys(directory)
    if unknown := set(excluded_ssh) - {key.name for key in keys}:
        raise Failure(f"{directory} has no private key {', '.join(sorted(unknown))}")
    for key in keys:
        if key.name in excluded_ssh:
            print(f"SSH   {key.name} is left out")
            continue
        print(f"SSH   {ssh_fingerprint(key)[0] or 'unknown fingerprint'} {key.name}")
        files[f"ssh/{key.name}"] = key.read_bytes()
        public = key.with_name(f"{key.name}.pub")
        if public.is_file():
            files[f"ssh/{public.name}"] = public.read_bytes()
    if not any(name.startswith("ssh/") for name in files):
        warn("the archive has no SSH keys")
    return files


def pack(files):
    buffer = io.BytesIO()
    now = int(time.time())
    with tarfile.open(fileobj=buffer, mode="w") as archive:
        for name in ("sops", "sops/age", "gnupg", "gnupg/openpgp-revocs.d", "ssh"):
            entry = tarfile.TarInfo(name)
            entry.type, entry.mode, entry.mtime = tarfile.DIRTYPE, 0o700, now
            archive.addfile(entry)
        for name, content in files.items():
            entry = tarfile.TarInfo(name)
            entry.size, entry.mode, entry.mtime = len(content), 0o600, now
            archive.addfile(entry, io.BytesIO(content))
    return buffer.getvalue()


def replace_file(path, write):
    """Calls write with a temporary file, then moves it to path in one step."""
    temporary = path.with_name(f".{path.name}.{secrets.token_hex(4)}.tmp")
    cleanup.paths.append(temporary)
    descriptor = os.open(temporary, os.O_CREAT | os.O_EXCL | os.O_RDWR, 0o600)
    with open(descriptor, "w+b") as file:
        write(file)
        file.flush()
        os.fsync(file.fileno())
    os.replace(temporary, path)
    directory = os.open(path.parent, os.O_RDONLY)
    try:
        os.fsync(directory)
    finally:
        os.close(directory)


def create(arguments):
    check_swap()
    target = archive_target(arguments.archive)
    if target.exists() and not confirm(f"{target} already exists and will be replaced."):
        raise Failure("nothing was written")
    guide = target.with_name(GUIDE_NAME)
    guide_text = Path(GUIDE).read_bytes() if GUIDE else None
    if guide_text and guide.exists() and guide.read_bytes() != guide_text:
        if not confirm(f"{guide} differs and will be replaced."):
            raise Failure("nothing was written")

    content = pack(collect(arguments.exclude_ssh))

    def encrypt(file):
        print("\nChoose the password of the archive. Do not keep it only in pass.", flush=True)
        if run(["age", "--passphrase"], input=content, stdout=file).returncode:
            raise Failure("age did not encrypt the archive")
        file.seek(0)
        if file.read(len(AGE_HEADER)) != AGE_HEADER or os.fstat(file.fileno()).st_size < len(content):
            raise Failure("age wrote an incomplete archive")

    if guide_text:
        replace_file(guide, lambda file: file.write(guide_text))
    replace_file(target, encrypt)
    print(f"\nWrote {target}")
    if guide_text:
        print(f"Wrote {guide}")
    print(f"Check it now: key-backup verify {target}")


# verify


def unpack(archive, directory):
    if not archive.is_file():
        raise Failure(f"{archive} does not exist")
    content = output(["age", "--decrypt", archive])
    try:
        with tarfile.open(fileobj=io.BytesIO(content)) as files:
            files.extractall(directory, filter="data")
    except tarfile.TarError as error:
        raise Failure("the archive has no readable tar file") from error
    for name in ("sops/age/keys.txt", "gnupg/secret-keys.asc", "gnupg/ownertrust.txt"):
        if not (directory / name).is_file():
            raise Failure(f"the archive has no {name}")


def isolated_environment(work, store):
    """The checked programs see only the keys from the archive."""
    home = work / "home"
    gnupg = work / "gpg"
    for directory in (home, gnupg):
        directory.mkdir(mode=0o700)
    cleanup.gnupg_homes.append(gnupg)
    pinentry = shutil.which("pinentry-tty")
    (gnupg / "gpg-agent.conf").write_text(f"pinentry-program {pinentry}\n" if pinentry else "")
    kept = ("PATH", "TERM", "LANG", "LC_ALL", "LOCALE_ARCHIVE")
    return {name: os.environ[name] for name in kept if name in os.environ} | {
        "HOME": str(home),
        "GNUPGHOME": str(gnupg),
        "GPG_TTY": os.ttyname(sys.stdin.fileno()),
        "PASSWORD_STORE_DIR": str(store),
        "SOPS_AGE_KEY_FILE": str(work / "keys/sops/age/keys.txt"),
    }


def verify_sops(work, env, dotfiles):
    archived = age_recipients(work / "keys/sops/age/keys.txt")
    if live_age_key().is_file() and not age_recipients(live_age_key()) <= archived:
        raise Failure("the SOPS key on this computer is not in the archive. Create a new archive")
    files = sorted(path for path in (dotfiles / "nix/secrets").glob("*") if path.is_file())
    if not files:
        raise Failure(f"{dotfiles}/nix/secrets has no secrets. Pass --dotfiles")
    for path in files:
        # Binary secrets are stored as JSON.
        kind = {".yaml": "yaml", ".yml": "yaml", ".env": "dotenv"}.get(path.suffix, "json")
        command = ["sops", "decrypt", "--input-type", kind, "--output-type", kind, path]
        if run(command, env=env, stdout=subprocess.DEVNULL).returncode:
            raise Failure(f"the SOPS key does not open {path.name}")
    print(f"SOPS  opened all {len(files)} secrets")


def entry_recipients(path, env):
    """Returns the key IDs an entry is encrypted to, without decrypting it."""
    command = ["gpg", "--batch", "--list-only", "--list-packets", path]
    listing = run(command, env=env, stderr=subprocess.DEVNULL).stdout.decode(errors="replace")
    return set(re.findall(r"^:pubkey enc packet:.* keyid ([0-9A-F]{16})", listing, re.MULTILINE))


def verify_gpg(work, env, store, entry):
    keys = work / "keys/gnupg"
    quiet = {"env": env, "stderr": subprocess.DEVNULL}
    output(["gpg", "--batch", "--import", keys / "secret-keys.asc"], **quiet)
    output(["gpg", "--batch", "--import-ownertrust", keys / "ownertrust.txt"], **quiet)
    archived = gpg_secret_keys(env)
    if missing := gpg_secret_keys().fingerprints - archived.fingerprints:
        raise Failure(
            f"the archive has no GPG key {', '.join(sorted(missing))}. Create a new archive"
        )
    for fingerprint, name in archived.names.items():
        print(f"GPG   {fingerprint} {name}")
        if not (keys / "openpgp-revocs.d" / f"{fingerprint}.rev").is_file():
            warn(f"the GPG key {fingerprint} has no revocation certificate")

    entries = {
        path.relative_to(store).with_suffix("").as_posix(): path
        for path in sorted(store.rglob("*.gpg"))
        if ".git" not in path.relative_to(store).parts
    }
    if not entries:
        raise Failure(f"{store} has no entries. Pass --store")
    # New entries need a trusted key for every line of .gpg-id.
    for id_file in store.rglob(".gpg-id"):
        for line in id_file.read_text().splitlines():
            if recipient := line.split("#")[0].strip():
                command = ["gpg", "--batch", "--encrypt", "--recipient", recipient]
                if run(command, input=b"", **quiet).returncode:
                    raise Failure(f"the archive has no trusted GPG key for {id_file}")

    key_ids = {fingerprint[-16:] for fingerprint in archived.fingerprints}
    opened_by = {name: entry_recipients(path, env) & key_ids for name, path in entries.items()}
    if entry is not None:
        if not opened_by.get(entry):
            raise Failure(f"no archived key opens the pass entry {entry}")
        samples = [entry]
    else:
        # One entry for each key that opens entries.
        samples = list({min(ids): name for name, ids in opened_by.items() if ids}.values())
    if not samples:
        raise Failure("no archived key opens any pass entry")
    for name in samples:
        print(f"pass  opens {name}. GPG may ask for the password of the GPG key.", flush=True)
        if run(["pass", "show", name], env=env, stdout=subprocess.DEVNULL).returncode:
            raise Failure(f"pass did not open {name}")
    readable = sum(bool(ids) for ids in opened_by.values())
    print(f"pass  {readable} of {len(entries)} entries are encrypted to archived keys")
    if closed := [name for name, ids in opened_by.items() if not ids]:
        warn(f"no archived key opens these entries: {', '.join(closed)}")


def verify_ssh(work):
    archived = set()
    for key in ssh_private_keys(work / "keys/ssh"):
        fingerprint, readable = ssh_fingerprint(key)
        if fingerprint is None:
            raise Failure(f"the SSH key {key.name} is damaged")
        archived.add(fingerprint)
        note = "" if readable else " has its own password, which was not checked"
        print(f"SSH   {fingerprint} {key.name}{note}")
    if not archived:
        warn("the archive has no SSH keys")
    for key in ssh_private_keys(Path.home() / ".ssh"):
        if ssh_fingerprint(key)[0] not in archived:
            warn(f"the SSH key {key.name} on this computer is not in the archive")


def verify(arguments):
    check_swap()
    archive = Path(arguments.archive).expanduser().resolve()
    if archive.is_dir():
        archive = archive / ARCHIVE_NAME
    store = arguments.store.expanduser().resolve()
    work = memory_directory()
    unpack(archive, work / "keys")
    env = isolated_environment(work, store)
    verify_sops(work, env, arguments.dotfiles.expanduser().resolve())
    verify_gpg(work, env, store, arguments.entry)
    verify_ssh(work)
    print("\nThe archive works.")


def parse_arguments():
    parser = argparse.ArgumentParser(prog="key-backup", description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(required=True)
    command = commands.add_parser("create", help="save the keys in an encrypted archive")
    command.add_argument("archive", help=f"file, or a directory for {ARCHIVE_NAME}")
    command.add_argument(
        "--exclude-ssh",
        metavar="NAME",
        action="append",
        default=[],
        help="leave out this private key from ~/.ssh, can be repeated",
    )
    command.set_defaults(run=create)
    command = commands.add_parser("verify", help="check that the archive opens the secrets")
    command.add_argument("archive", help=f"file, or a directory with {ARCHIVE_NAME}")
    command.add_argument("--entry", help="pass entry to open instead of the first one")
    command.add_argument("--dotfiles", type=Path, default=Path("~/dotfiles"))
    command.add_argument(
        "--store",
        type=Path,
        default=Path(os.environ.get("PASSWORD_STORE_DIR") or "~/.password-store"),
    )
    command.set_defaults(run=verify)
    return parser.parse_args()


def main():
    arguments = parse_arguments()
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    if not sys.stdin.isatty():
        sys.exit("key-backup needs a terminal, because age asks for the password there")
    os.environ["GPG_TTY"] = os.ttyname(sys.stdin.fileno())
    cleanup.save_terminal()
    for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(number, interrupt)
    try:
        try:
            arguments.run(arguments)
        finally:
            cleanup.run()
    except Interrupted as interrupted:
        # The signal may have stopped the first cleanup. Later signals are ignored.
        cleanup.run()
        with contextlib.suppress(OSError):
            print("\nInterrupted. Temporary files are deleted.", file=sys.stderr)
        sys.exit(128 + interrupted.args[0])
    except EOFError:
        sys.exit("Error: no answer")
    except (Failure, OSError) as error:
        sys.exit(f"Error: {error}")


if __name__ == "__main__":
    main()
