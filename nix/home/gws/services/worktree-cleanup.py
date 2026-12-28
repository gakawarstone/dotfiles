"""Report T3 Code worktrees and remove the ones whose work is safely merged.

A worktree is removed only when every check passes. A check that fails or cannot
be done keeps it. Without --remove, nothing is deleted. Local branches always stay.
"""

import argparse
import collections
import fcntl
import functools
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

DAY = 24 * 60 * 60
MERGED_AGE = 14 * DAY
QUIET_AGE = 7 * DAY
# Searching the home folder for links takes seconds, so removals share a result.
LINKS_AGE = 60

HOME = Path.home()
ROOT = (HOME / ".t3/worktrees").resolve()
T3_STATE = HOME / ".t3/userdata"
PROC = Path("/proc")

# Package managers and tools create these again.
RESTORABLE = {
    ".gradle",
    ".kotlin",
    ".mypy_cache",
    ".pytest_cache",
    ".ruff_cache",
    ".venv",
    "__pycache__",
    "node_modules",
}
IN_PROGRESS = (
    "rebase-merge",
    "rebase-apply",
    "sequencer",
    "MERGE_HEAD",
    "CHERRY_PICK_HEAD",
    "REVERT_HEAD",
    "BISECT_LOG",
    "index.lock",
)
# These hide their files from other processes of the same user.
OPAQUE = {"systemd", "(sd-pam)", "gpg-agent", "scdaemon", "ssh-agent"}
# Configuration that starts programs. Histories and caches also name worktrees.
CONFIGS = (
    ".bashrc",
    ".profile",
    ".zshrc",
    ".gitconfig",
    ".ssh/config",
    ".claude/settings.json",
    ".config/autostart",
    ".config/environment.d",
    ".config/fish",
    ".config/git",
    ".config/hypr",
    ".config/opencode",
    ".config/quickshell",
    ".config/systemd/user",
    ".local/bin",
    ".local/share/applications",
    ".t3/userdata/settings.json",
)
GITHUB = re.compile(
    r"(?:https?://(?:[^/@]*@)?(?:www\.)?github\.com/"
    r"|(?:ssh://)?git@(?:ssh\.)?github\.com(?::\d+/|[:/]))"
    r"([^/]+)/([^/]+?)(?:\.git)?/?"
)
PULL_REQUESTS = """
query($owner: String!, $name: String!, $branch: String, $endCursor: String) {
  repository(owner: $owner, name: $name) {
    pullRequests(first: 100, after: $endCursor, headRefName: $branch) {
      nodes { number state mergedAt headRefName headRefOid }
      pageInfo { hasNextPage endCursor }
    }
  }
}
"""

Reason = collections.namedtuple("Reason", "kind text")


class Unverified(Exception):
    """A check could not be done, so nothing may be removed on its account."""


def run(*command, ok=(0,), timeout=300, **options):
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    env |= {
        "LC_ALL": "C",
        "GIT_OPTIONAL_LOCKS": "0",
        "GIT_TERMINAL_PROMPT": "0",
        # Never ask a Docker context on another machine.
        "DOCKER_HOST": "unix:///run/docker.sock",
    }
    try:
        result = subprocess.run(
            command,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            encoding="utf-8",
            errors="surrogateescape",
            timeout=timeout,
            **options,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        raise Unverified(f"{command[0]} did not finish") from error
    if result.returncode not in ok:
        # Error output can contain addresses with credentials.
        raise Unverified(f"{command[0]} failed with status {result.returncode}")
    return result.stdout


def git(directory, *args, **options):
    # A stale file monitor could hide changes.
    return run(
        "git", "-c", "core.fsmonitor=false", "-C", str(directory), *args, **options
    )


def printable(text):
    return "".join(c if c.isprintable() else "?" for c in str(text))


def shorten(names):
    names = sorted(names)
    more = f" and {len(names) - 3} more" if len(names) > 3 else ""
    return ", ".join(names[:3]) + more


def find_folders():
    folders = []
    for project in sorted(ROOT.iterdir()):
        if project.is_symlink() or not project.is_dir() or (project / ".git").exists():
            folders.append(project)
        else:
            folders += sorted(project.iterdir())
    return folders


def folder_of(path):
    """Return the worktree folder that contains path, if any."""
    if not path.startswith(f"{ROOT}/"):
        return None
    return first_folders(*os.path.normpath(path)[len(str(ROOT)) + 1 :].split("/")[:2])


@functools.cache
def first_folders(project, name=None):
    if name is None or (ROOT / project / ".git").exists():
        return ROOT / project
    return ROOT / project / name


def add(found, path, text):
    folder = folder_of(path)
    if folder:
        found.setdefault(folder, text)


def lookup(found, folder):
    """Something that uses a project folder uses all worktrees in it."""
    return found.get(folder) or found.get(folder.parent)


def mentioned(text):
    return re.findall(re.escape(str(ROOT)) + r"/[^\s\0'\"`:;,=|&$*()<>\[\]{}]+", text)


# --- Who uses a worktree ------------------------------------------------------


def find_processes():
    found = {}
    for process in PROC.iterdir():
        if not process.name.isdigit():
            continue
        try:
            status = (process / "stat").read_text(errors="replace")
            state, parent = status.rpartition(")")[2].split()[:2]
            if state == "Z" or parent == str(os.getpid()):
                # Commands of this script read the worktrees.
                continue
            name = (process / "comm").read_text(errors="replace").strip()
            label = f"process {process.name} ({name})"
            arguments = (process / "cmdline").read_text(errors="surrogateescape")
            for path in mentioned(arguments):
                add(found, path, label)
            if process.stat().st_uid != os.getuid():
                # Only root can look further into processes of other users.
                continue
            links = [process / "cwd", process / "root", process / "exe"]
            links += (process / "fd").iterdir()
            for link in links:
                try:
                    add(found, os.readlink(link), label)
                except FileNotFoundError:
                    pass
            maps = (process / "maps").read_text(errors="surrogateescape")
            for path in mentioned(maps):
                add(found, path, label)
        except (FileNotFoundError, ProcessLookupError):
            continue
        except PermissionError as error:
            if name not in OPAQUE:
                raise Unverified(f"{label} cannot be inspected") from error
    return found


def find_mounts():
    found = {}
    for line in (PROC / "self/mountinfo").read_text().splitlines():
        for field in line.split()[3:5]:
            path = re.sub(r"\\([0-7]{3})", lambda m: chr(int(m[1], 8)), field)
            add(found, path, "mount point")
    return found


def find_containers():
    """Stopped containers count too, because they can start again."""
    found = {}
    if not shutil.which("docker"):
        return found
    ids = run("docker", "ps", "--all", "--quiet", "--no-trunc").split()
    for container in json.loads(run("docker", "inspect", *ids)) if ids else []:
        label = f"container {container['Name'].lstrip('/')}"
        for mount in container.get("Mounts") or []:
            add(found, mount.get("Source") or "", label)
        labels = (container.get("Config") or {}).get("Labels") or {}
        for key, value in labels.items():
            if key.startswith("com.docker.compose.project."):
                for path in value.split(","):
                    add(found, path, label)
    volumes = run("docker", "volume", "ls", "--quiet").split()
    for volume in (
        json.loads(run("docker", "volume", "inspect", *volumes)) if volumes else []
    ):
        device = (volume.get("Options") or {}).get("device") or ""
        add(found, device, f"volume {volume['Name']}")
    return found


def timestamp(value):
    return datetime.fromisoformat(value).timestamp()


def open_threads_database():
    databases = {
        path: max(p.stat().st_mtime for p in (path, Path(f"{path}-wal")) if p.exists())
        for path in T3_STATE.glob("state*.sqlite")
        if re.fullmatch(r"state(v\d+)?\.sqlite", path.name)
    }
    if not databases:
        raise Unverified("the T3 Code database is missing")
    # A later version of T3 Code may move to a new file and leave this one behind.
    path = max(databases, key=databases.get)
    if path.name != "statev2.sqlite":
        raise Unverified(f"the T3 Code database {path.name} is not supported")
    # Without a write-ahead log nobody has it open, and SQLite would create one.
    mode = "mode=ro" if Path(f"{path}-wal").exists() else "immutable=1"
    return sqlite3.connect(f"{path.as_uri()}?{mode}", uri=True, timeout=30)


def find_threads(now):
    """A thread is finished once it is settled, archived or deleted."""
    found = {}
    try:
        database = open_threads_database()
        try:
            threads = database.execute(
                "SELECT thread_id, archived_at, deleted_at, updated_at, payload_json"
                " FROM orchestration_v2_projection_threads"
            ).fetchall()
            sessions = database.execute(
                "SELECT payload_json FROM orchestration_v2_projection_provider_sessions"
                " WHERE status <> 'stopped'"
            ).fetchall()
            tasks = database.execute(
                "SELECT thread_id, workspace_strategy_json"
                " FROM scheduled_tasks WHERE enabled"
            ).fetchall()
            projects = database.execute(
                "SELECT workspace_root FROM projection_projects"
                " WHERE deleted_at IS NULL"
            ).fetchall()
        finally:
            database.close()
        scheduled = {thread for thread, _ in tasks}
        for thread, archived, deleted, updated, payload in threads:
            data = json.loads(payload)
            path = data["worktreePath"]
            if deleted or not path:
                continue
            finished = archived or data["settledAt"]
            if thread in scheduled:
                add(found, path, "a scheduled task uses its T3 Code thread")
            elif data.get("pinnedAt"):
                add(found, path, "its T3 Code thread is pinned")
            elif not finished or data["settledOverride"] == "active":
                add(found, path, "its T3 Code thread is not settled")
            elif timestamp(updated) > now - QUIET_AGE:
                add(found, path, "its T3 Code thread changed in the last 7 days")
        for (payload,) in sessions:
            add(found, json.loads(payload)["cwd"] or "", "T3 Code session is open")
        for _, strategy in tasks:
            for path in mentioned(strategy or ""):
                add(found, path, "a T3 Code scheduled task uses it")
        for (path,) in projects:
            add(found, path, "it is a T3 Code project")
    except (sqlite3.Error, OSError, KeyError, TypeError, ValueError) as error:
        raise Unverified("the T3 Code database cannot be read") from error
    return found


# --- Links and configuration that point into a worktree -----------------------


def link_targets(link, target):
    """List every step of a link, such as home -> Nix store -> worktree."""
    return follow(os.path.normpath(os.path.join(os.path.dirname(link), target)))


@functools.lru_cache(maxsize=2**18)
def follow(path):
    steps = [path]
    while len(steps) < 40 and os.path.islink(path):
        path = os.path.normpath(os.path.join(os.path.dirname(path), os.readlink(path)))
        steps.append(path)
    steps.append(os.path.realpath(path))
    return steps


def find(places, *expression):
    """Run find and return its NUL-separated fields."""
    # Status 1 is normal: a folder of another user is not readable. The mark shows
    # that find understood its arguments and did not just return nothing.
    fields = run(
        "find",
        *map(str, places),
        "-xdev",
        *("(", "-path", str(places[0]), "-printf", r"mark\0", ")", ","),
        *expression,
        ok=(0, 1),
    ).split("\0")
    if "mark" not in fields[:4]:
        raise Unverified("find returned nothing")
    fields.remove("mark")
    return fields[:-1]


def find_links(repositories):
    found = {}
    follow.cache_clear()
    places = [p for p in (HOME, Path("/etc"), Path("/usr/local")) if p.is_dir()]
    output = find(
        places,
        *("-path", str(ROOT), "-prune", "-o", "-type", "l", "-printf", r"%p\0%l\0"),
    )
    for link, target in zip(output[::2], output[1::2]):
        for path in link_targets(link, target):
            add(found, path, f"link {link}")

    configs = [HOME / name for name in CONFIGS]
    configs += [repository / "config" for repository in repositories]
    files = []
    for config in configs:
        if config.is_dir():
            for directory, _, names in os.walk(config, followlinks=True):
                files += [Path(directory, name) for name in names]
        else:
            files.append(config)
    for file in files:
        try:
            if file.is_file() and file.stat().st_size < 2**21:
                for path in mentioned(file.read_text(errors="surrogateescape")):
                    add(found, path, f"configuration {file}")
        except FileNotFoundError:
            pass
        except OSError as error:
            raise Unverified(f"{file} cannot be read") from error
    return found


def scan(place, now):
    """Look through files once for everything Git does not report."""
    output = find(
        [place],
        *("(", "-type", "l", "-printf", r"link\0%p\0%l\0", ")", ","),
        *("(", "-name", ".git", "-printf", r"git\0%p\0\0", ")", ","),
        *("(", "-type", "d", "("),
        *("!", "-writable", "-o", "!", "-readable", "-o", "!", "-executable"),
        *(")", "-printf", r"locked\0%p\0\0", ")", ","),
        *("(", "-newermt", f"@{int(now - QUIET_AGE)}", "-printf", r"new\0%p\0\0", ")"),
    )
    contents = {}
    crossing = {}
    for kind, path, target in zip(output[::3], output[1::3], output[2::3]):
        folder = folder_of(path)
        if not folder:
            continue
        entry = contents.setdefault(folder, {})
        if kind in entry:
            continue
        if kind == "link":
            for step in link_targets(path, target):
                if folder_of(step) != folder:
                    add(crossing, step, f"link {path}")
        elif kind != "git" or Path(path).parent != folder:
            entry.setdefault(kind, os.path.relpath(path, folder))
    return contents, crossing


# --- Git and GitHub -----------------------------------------------------------


class Worktree:
    """The Git state of one folder. Reasons say why it has to stay."""

    def __init__(self, folder):
        self.folder = folder
        self.reasons = []
        self.changes = None
        self.head = self.branch = self.repository = None
        self.branches = set()
        self.remotes = []
        try:
            self.read()
        except Unverified as error:
            self.keep("unverified", f"Git state is unknown: {error}")
        except (OSError, ValueError, IndexError, StopIteration):
            self.keep("unverified", "Git state is unknown")

    def keep(self, kind, text):
        self.reasons.append(Reason(kind, text))

    def read(self):
        folder = self.folder
        if folder.is_symlink() or not (folder / ".git").is_file():
            return self.keep("not a worktree", "not a Git worktree")
        top, directory, common = git(
            folder,
            "rev-parse",
            "--path-format=absolute",
            "--show-toplevel",
            "--absolute-git-dir",
            "--git-common-dir",
        ).splitlines()
        directory, common = Path(directory), Path(common)
        registered = directory / "gitdir"
        if (
            Path(top) != folder
            or directory.parent != common / "worktrees"
            or not registered.is_file()
            or Path(registered.read_text().strip()) != folder / ".git"
        ):
            return self.keep("not a worktree", "not a registered Git worktree")
        self.repository = common

        if (directory / "locked").exists():
            self.keep("locked", "the worktree is locked")
        running = [name for name in IN_PROGRESS if (directory / name).exists()]
        if running:
            self.keep("in progress", f"unfinished Git operation: {shorten(running)}")
        if any(p.is_file() for p in (directory / "refs").rglob("*")):
            self.keep("private refs", "it has refs that exist only in this worktree")

        self.read_status()
        self.read_index()
        if self.branch:
            self.read_stashes()
            self.read_history()
        for line in git(folder, "remote", "-v").splitlines():
            match = GITHUB.fullmatch(line.split("\t")[1].rpartition(" (")[0])
            if match and match.groups() not in self.remotes:
                self.remotes.append(match.groups())

    def read_status(self):
        entries = iter(
            git(
                self.folder,
                "status",
                "--porcelain=v2",
                "--branch",
                "-z",
                "--untracked-files=all",
                "--ignored=matching",
                "--ignore-submodules=none",
            ).split("\0")
        )
        self.changes = 0
        ignored = set()
        for entry in entries:
            if entry.startswith("# branch.oid "):
                self.head = entry.split(" ", 2)[2]
            elif entry.startswith("# branch.head "):
                self.branch = entry.split(" ", 2)[2]
            elif entry.startswith("! "):
                path = entry[2:].rstrip("/")
                if not self.restorable(path):
                    ignored.add(path)
            elif entry[:2] in ("1 ", "2 ", "u ", "? "):
                self.changes += 1
                if entry[0] == "2":
                    next(entries)
        if self.branch == "(detached)":
            self.branch = None
            self.keep("detached", "HEAD is detached")
        if self.changes:
            self.keep("changes", f"{self.changes} uncommitted changes")
        if ignored:
            self.keep("ignored files", f"ignored files: {shorten(ignored)}")

    def restorable(self, path):
        if RESTORABLE.intersection(Path(path).parts):
            return True
        file = self.folder / path
        if file.is_symlink():
            # The link that `nix build` leaves behind.
            return os.readlink(file).startswith("/nix/store/")
        if not file.is_dir():
            return False
        names = {entry.name for entry in file.iterdir()}
        if file.name == ".cache":
            # Built programs. Agents also keep notes and results in .cache.
            return names == {"bin"}
        if names == {"docs.go", "swagger.json", "swagger.yaml"}:
            with open(file / "docs.go", encoding="utf-8", errors="replace") as code:
                return "GENERATED BY SWAG" in code.readline().upper()
        return False

    def read_index(self):
        tracked = git(self.folder, "ls-files", "-v", "-z").split("\0")
        if any(entry and (entry[0].islower() or entry[0] == "S") for entry in tracked):
            self.keep("hidden changes", "Git is told to ignore changes in some files")
        for entry in git(self.folder, "ls-files", "--stage", "-z").split("\0"):
            if entry.startswith("160000 "):
                path = self.folder / entry.split("\t", 1)[1]
                if path.is_dir() and any(path.iterdir()):
                    self.keep("submodule", "it has a checked out submodule")
                    break

    def read_stashes(self):
        for subject in git(self.folder, "stash", "list", "--format=%gs").splitlines():
            match = re.match(r"(?:WIP on|On) ([^:]+): ", subject)
            if not match:
                self.keep("stash", "the repository has a stash of unknown origin")
            elif match[1] == self.branch:
                self.keep("stash", "its branch has a stash")
            else:
                continue
            return

    def read_history(self):
        """HEAD's own log goes with the worktree. The branch keeps its log."""
        log = ("log", "--walk-reflogs", "--format=%H")
        mine = set(git(self.folder, *log, "HEAD", "--").split())
        kept = set(git(self.folder, *log, f"refs/heads/{self.branch}", "--").split())
        # The options have to come first: --not applies to what follows it.
        revisions = [*sorted(mine), "--not", "--all", *sorted(kept)]
        lost = git(
            self.folder,
            "rev-list",
            "--ignore-missing",
            "--stdin",
            input="\n".join(revisions) + "\n",
        ).split()
        if lost:
            self.keep("history", f"{len(lost)} commits are only in the log of HEAD")
        self.branches = {self.branch}
        upstream = git(
            self.folder, "config", f"branch.{self.branch}.merge", ok=(0, 1)
        ).strip()
        if upstream.startswith("refs/heads/"):
            self.branches.add(upstream.removeprefix("refs/heads/"))


def fetch_pull_requests(repository, branch=None):
    owner, name = repository
    command = ["gh", "api", "graphql", "--paginate", "--hostname", "github.com"]
    command += ["-f", f"query={PULL_REQUESTS}", "-f", f"owner={owner}"]
    command += ["-f", f"name={name}"]
    if branch:
        command += ["-f", f"branch={branch}"]
    command += ["--jq", ".data.repository.pullRequests | tojson"]
    try:
        pages = [json.loads(line) for line in run(*command).splitlines()]
        if not pages or pages[-1]["pageInfo"]["hasNextPage"]:
            raise Unverified("the list is incomplete")
        return [
            node | {"merged": timestamp(node["mergedAt"]) if node["mergedAt"] else None}
            for page in pages
            for node in page["nodes"]
        ]
    except (Unverified, KeyError, TypeError, ValueError) as error:
        raise Unverified(f"GitHub did not list {owner}/{name}") from error


def check_pull_request(worktree, results, now):
    """Return a short state for the report and the reasons to keep the worktree."""
    if not worktree.remotes:
        return "-", [Reason("not on GitHub", "the repository has no GitHub remote")]
    if not worktree.branch:
        # Already kept: T3 Code cannot create a detached worktree again.
        return "-", []
    pulls = []
    for remote in worktree.remotes:
        if isinstance(results[remote], Unverified):
            return "unknown", [Reason("unverified", str(results[remote]))]
        pulls += [p for p in results[remote] if p["headRefName"] in worktree.branches]
    if not pulls:
        return "none", [Reason("no merged PR", "no pull request for its branch")]

    def label(pull):
        return f"#{pull['number']} {pull['state'].lower()}"

    still_open = [p for p in pulls if p["state"] == "OPEN"]
    if still_open:
        text = f"pull request #{still_open[0]['number']} is open"
        return label(still_open[0]), [Reason("open PR", text)]
    merged = [p for p in pulls if p["state"] == "MERGED"]
    if not merged:
        text = "its pull request was closed without a merge"
        return label(pulls[-1]), [Reason("no merged PR", text)]
    # Compare commits, because a squash or rebase leaves none of them in master.
    exact = [p for p in merged if p["headRefOid"] == worktree.head]
    latest = max(exact or merged, key=lambda p: p["merged"])
    age = now - latest["merged"]
    state = f"{label(latest)} {max(0, int(age // DAY))}d"
    if not exact:
        text = f"HEAD is not the last commit of merged #{latest['number']}"
        return state, [Reason("other commits", text)]
    if age <= MERGED_AGE:
        text = f"#{latest['number']} was merged less than 14 days ago"
        return state, [Reason("merged recently", text)]
    return state, []


# --- Putting the checks together ----------------------------------------------


class Checks:
    """Results that concern all worktrees. A failed one keeps every worktree."""

    def __init__(self):
        self.repositories = []
        self.failures = {}
        self.uses = {}
        self.contents = {}
        self.links_checked = 0

    def attempt(self, name, check, *args):
        try:
            self.uses[name] = check(*args)
            self.failures.pop(name, None)
        except Unverified as error:
            self.failures[name] = Reason("unverified", f"not checked: {error}")
        except (OSError, ValueError, KeyError, TypeError, IndexError):
            self.failures[name] = Reason("unverified", f"not checked: {name}")

    def refresh_use(self):
        self.attempt("processes", find_processes)
        self.attempt("mounts", find_mounts)
        self.attempt("containers", find_containers)
        self.attempt("threads", find_threads, time.time())

    def refresh_links(self):
        started = time.time()
        self.attempt("links", find_links, self.repositories)
        self.attempt("contents", self.scan, ROOT)
        failed = self.failures.keys() & {"links", "contents"}
        self.links_checked = 0 if failed else started

    def scan(self, place):
        contents, crossing = scan(place, time.time())
        if place == ROOT:
            self.contents = contents
        else:
            self.contents[place] = contents.get(place, {})
            # Links from other worktrees keep the result of the full scan.
            crossing = self.uses.get("contents", {})
        return crossing

    def reasons(self, folder):
        reasons = list(self.failures.values())
        kinds = {
            "processes": ("in use", "used by {}"),
            "mounts": ("in use", "used by {}"),
            "containers": ("in use", "used by {}"),
            "threads": ("T3 Code", "{}"),
            "links": ("link", "{} points to it"),
            "contents": ("link", "{} points to it"),
        }
        for name, (kind, text) in kinds.items():
            use = lookup(self.uses.get(name, {}), folder)
            if use:
                reasons.append(Reason(kind, text.format(use)))
        contents = self.contents.get(folder, {})
        if "git" in contents:
            reasons.append(
                Reason("nested repository", f"nested repository at {contents['git']}")
            )
        if "locked" in contents:
            text = f"no permission to delete {contents['locked']}"
            reasons.append(Reason("permissions", text))
        if "new" in contents:
            text = f"changed in the last 7 days: {contents['new']}"
            reasons.append(Reason("recent activity", text))
        return reasons


def recheck(folder, checks):
    """Do every check again and return the worktree and the reasons to keep it."""
    worktree = Worktree(folder)
    checks.refresh_use()
    if time.time() - checks.links_checked > LINKS_AGE:
        checks.refresh_links()
    else:
        checks.attempt("contents", checks.scan, folder)
    results = {}
    for remote in worktree.remotes:
        try:
            results[remote] = [
                pull
                for branch in sorted(worktree.branches)
                for pull in fetch_pull_requests(remote, branch)
            ]
        except Unverified as error:
            results[remote] = error
    _, reasons = check_pull_request(worktree, results, time.time())
    return worktree, worktree.reasons + reasons + checks.reasons(folder)


def remove(worktree):
    # Git refuses on its own when files changed or a submodule is checked out.
    command = ["git", f"--git-dir={worktree.repository}", "worktree", "remove"]
    try:
        run(*command, "--", str(worktree.folder), timeout=1800)
    except Unverified:
        return False
    return not worktree.folder.exists()


def measure():
    """Files with several hard links count once, for the first folder du reads."""
    output = run("du", "-0", "-x", "-B1", "-d2", str(ROOT), ok=(0, 1)).split("\0")
    sizes = (line.split("\t", 1) for line in output if line)
    return {Path(path): int(size) for size, path in sizes}


def freed(folders):
    """Deleting a file frees space only when all its hard links go."""
    if not folders:
        return 0
    places = [str(folder) for folder in folders]
    output = run("find", *places, "-xdev", "-printf", r"%i %n %b %y\n", ok=(0, 1))
    total = 0
    shared = collections.Counter()
    for line in output.splitlines():
        inode, links, blocks, kind = line.split()
        if kind == "d" or links == "1":
            total += int(blocks)
        else:
            shared[inode, int(links), int(blocks)] += 1
    total += sum(b for (_, links, b), seen in shared.items() if seen >= links)
    return total * 512


def human(size):
    if size is None:
        return "?"
    for unit in ("B", "K", "M", "G"):
        if size < 1024 or unit == "G":
            return f"{size:.0f}{unit}" if unit in "BK" else f"{size:.1f}{unit}"
        size /= 1024


def report(rows, sizes):
    print(f"{'':6} {'SIZE':>7} {'CHANGES':>7} {'PULL REQUEST':18} WORKTREE")
    for worktree, state, reasons in rows:
        action = "keep" if reasons else "remove"
        changes = "?" if worktree.changes is None else worktree.changes
        name = worktree.folder.relative_to(ROOT)
        size = human(sizes.get(worktree.folder))
        line = f"{action:6} {size:>7} {changes:>7} {state:18} {name}"
        details = "; ".join(reason.text for reason in reasons)
        print(printable(line + (f": {details}" if details else "")))

    kept = [row for row in rows if row[2]]
    print(f"\n{len(rows)} folders, {human(sizes.get(ROOT))}. {len(kept)} stay:")
    every = collections.Counter()
    only = collections.Counter()
    for _, _, reasons in kept:
        kinds = {reason.kind for reason in reasons}
        every.update(kinds)
        if len(kinds) == 1:
            only.update(kinds)
    for kind, count in every.most_common():
        print(f"  {count:4} {kind} (the only reason for {only[kind]})")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--remove", action="store_true", help="remove the worktrees that pass"
    )
    args = parser.parse_args()
    if not ROOT.is_dir():
        print("No worktrees on this machine.")
        return 0
    if ROOT != HOME / ".t3/worktrees":
        # Paths in processes and configuration would not match.
        print("The worktree folder is behind a link, so nothing is checked.")
        return 1

    state_home = os.environ.get("XDG_STATE_HOME") or HOME / ".local/state"
    directory = Path(state_home) / "worktree-cleanup"
    directory.mkdir(parents=True, exist_ok=True)
    with open(directory / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        return clean(args.remove)


def clean(removing):
    checks = Checks()
    now = time.time()
    with ThreadPoolExecutor(8) as pool:
        measured = pool.submit(measure)
        worktrees = list(pool.map(Worktree, find_folders()))
        checks.repositories = sorted({w.repository for w in worktrees if w.repository})
        links = pool.submit(checks.refresh_links)
        remotes = sorted({remote for w in worktrees for remote in w.remotes})
        requests = {r: pool.submit(fetch_pull_requests, r) for r in remotes}
        checks.refresh_use()
        links.result()
        results = {r: f.exception() or f.result() for r, f in requests.items()}
        try:
            sizes = measured.result()
        except Unverified:
            sizes = {}

    rows = []
    for worktree in worktrees:
        state, reasons = check_pull_request(worktree, results, now)
        if any(reason.kind == "not a worktree" for reason in worktree.reasons):
            state, reasons = "-", []
        reasons = worktree.reasons + reasons + checks.reasons(worktree.folder)
        rows.append((worktree, state, reasons))
    report(rows, sizes)

    passed = [worktree for worktree, _, reasons in rows if not reasons]
    try:
        space = human(freed(w.folder for w in passed) if passed else 0)
    except Unverified:
        space = "an unknown amount"
    failed = bool(checks.failures) or any(
        isinstance(result, Exception) for result in results.values()
    )
    if not removing:
        print(f"\n{len(passed)} can go and would free {space}. Nothing was removed.")
        return int(failed)

    print(f"\nRemoving {len(passed)}, which frees up to {space}.", flush=True)
    for worktree in passed:
        name = printable(worktree.folder.relative_to(ROOT))
        latest, reasons = recheck(worktree.folder, checks)
        if reasons:
            details = "; ".join(reason.text for reason in reasons)
            print(printable(f"kept {name}: {details}"), flush=True)
        elif remove(latest):
            print(f"removed {name}", flush=True)
        else:
            print(f"failed to remove {name}", flush=True)
            failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
