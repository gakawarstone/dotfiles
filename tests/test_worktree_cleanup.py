import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest
from datetime import datetime, timezone
from pathlib import Path

SCRIPT = (
    Path(__file__).resolve().parents[1] / "nix/home/gws/services/worktree-cleanup.py"
)
DAY = 24 * 60 * 60

FAKE_GH = """#!{python}
import json, os, sys
data = json.load(open(os.environ["FAKE"] + "/data.json"))
fields = dict(a.split("=", 1) for a in sys.argv if "=" in a and "query=" not in a)
branch = fields.get("branch")
late = data.get("late_gh") if branch else None
if data.get("gh_down") or late == "down":
    sys.exit("https://user:secret-token@github.com failed")
if fields["owner"] + "/" + fields["name"] != "example/project":
    sys.exit("unexpected repository")
nodes = late or data["pulls"]
nodes = [n for n in nodes if branch in (None, n["headRefName"])]
more = bool(data.get("incomplete"))
print(json.dumps({"nodes": nodes, "pageInfo": {"hasNextPage": more}}))
"""
FAKE_DOCKER = """#!{python}
import json, os, sys
data = json.load(open(os.environ["FAKE"] + "/data.json"))
if data.get("docker_down"):
    sys.exit(1)
key = "volumes" if sys.argv[1] == "volume" else "containers"
items = data.get(key, [])
if "inspect" in sys.argv:
    print(json.dumps(items))
else:
    print("\\n".join(i["Name"].lstrip("/") for i in items))
"""


def date(days):
    moment = datetime.fromtimestamp(time.time() - days * DAY, timezone.utc)
    return moment.isoformat().replace("+00:00", "Z")


class WorktreeCleanupTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name).resolve() / "home"
        self.fake = self.home.parent / "fake"
        self.fake.mkdir()
        for name, text in (("gh", FAKE_GH), ("docker", FAKE_DOCKER)):
            (self.fake / name).write_text(text.replace("{python}", sys.executable))
            (self.fake / name).chmod(0o755)
        self.env = {
            "PATH": f"{self.fake}:{os.environ['PATH']}",
            "HOME": str(self.home),
            "FAKE": str(self.fake),
            "GIT_CONFIG_NOSYSTEM": "1",
        }

        self.repository = self.home / "code/project"
        self.repository.mkdir(parents=True)
        (self.home / ".gitconfig").write_text(
            "[user]\nname = Test\nemail = test@example.com\n"
            '[init]\ndefaultBranch = master\n[protocol "file"]\nallow = always\n'
        )
        self.git("init", "--quiet")
        (self.repository / ".gitignore").write_text(
            "node_modules\n.venv\n.env\n*.sqlite\nresult\ncache/\n.cache/\ndocs/\n"
        )
        (self.repository / "file").write_text("one\n")
        self.git("add", ".")
        self.git("commit", "--quiet", "-m", "first")
        self.git("remote", "add", "origin", "https://t:pw@github.com/example/project")

        self.root = self.home / ".t3/worktrees"
        self.worktree = self.add_worktree("feature")
        self.pulls = [self.pull(1, "feature")]
        self.threads = [self.thread()]
        self.data = {}
        self.sessions = []
        self.tasks = []
        self.projects = [str(self.repository)]

    def git(self, *args, cwd=None):
        return subprocess.run(
            ["git", *args],
            cwd=cwd or self.repository,
            env=self.env,
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()

    def add_worktree(self, branch):
        """The branch has a commit that master lacks, as after a squash merge."""
        path = self.root / "project" / branch
        self.git("worktree", "add", "--quiet", "-b", branch, str(path))
        self.commit(path, branch)
        return path

    def commit(self, path, text):
        (path / "file").write_text(text + "\n")
        self.git("commit", "--quiet", "-am", text, cwd=path)

    def pull(self, number, branch, state="MERGED", days=20):
        return {
            "number": number,
            "state": state,
            "mergedAt": date(days) if state == "MERGED" else None,
            "headRefName": branch,
            "headRefOid": self.git("rev-parse", branch),
        }

    def thread(self, **changes):
        return {
            "worktreePath": str(self.worktree),
            "settledAt": date(20),
            "settledOverride": "settled",
            "pinnedAt": None,
            "updated": date(20),
            "archived": None,
            "deleted": None,
        } | changes

    def write_threads(self):
        state = self.home / ".t3/userdata"
        state.mkdir(exist_ok=True)
        path = state / "statev2.sqlite"
        path.unlink(missing_ok=True)
        database = sqlite3.connect(path)
        database.executescript(
            "CREATE TABLE orchestration_v2_projection_threads"
            " (thread_id, archived_at, deleted_at, updated_at, payload_json);"
            "CREATE TABLE orchestration_v2_projection_provider_sessions"
            " (status, payload_json);"
            "CREATE TABLE scheduled_tasks"
            " (thread_id, workspace_strategy_json, enabled);"
            "CREATE TABLE projection_projects (workspace_root, deleted_at);"
        )
        for number, thread in enumerate(self.threads):
            database.execute(
                "INSERT INTO orchestration_v2_projection_threads VALUES (?,?,?,?,?)",
                (
                    f"thread-{number}",
                    thread["archived"],
                    thread["deleted"],
                    thread["updated"],
                    json.dumps(thread),
                ),
            )
        for status, cwd in self.sessions:
            database.execute(
                "INSERT INTO orchestration_v2_projection_provider_sessions"
                " VALUES (?,?)",
                (status, json.dumps({"cwd": cwd})),
            )
        database.executemany("INSERT INTO scheduled_tasks VALUES (?,?,?)", self.tasks)
        for project in self.projects:
            database.execute(
                "INSERT INTO projection_projects VALUES (?, NULL)", (project,)
            )
        database.commit()
        database.close()

    def run_script(self, *args, code=0, age=True, threads=True):
        if threads:
            self.write_threads()
        (self.fake / "data.json").write_text(
            json.dumps({"pulls": self.pulls} | self.data)
        )
        if age and self.root.exists():
            old = time.time() - 30 * DAY
            for directory, folders, files in os.walk(self.root):
                for name in [".", *folders, *files]:
                    path = os.path.join(directory, name)
                    os.utime(path, (old, old), follow_symlinks=False)
        result = subprocess.run(
            [sys.executable, "-B", str(SCRIPT), *args],
            env=self.env,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        self.assertNotIn("pw@", result.stdout + result.stderr)
        self.assertNotIn("secret-token", result.stdout + result.stderr)
        return result.stdout

    def assert_kept(self, reason, **options):
        output = self.run_script("--remove", **options)
        self.assertTrue(self.worktree.exists(), output)
        self.assertIn(reason, output)
        self.assertNotIn("removed", output)
        return output

    def assert_removed(self):
        output = self.run_script("--remove")
        self.assertFalse(self.worktree.exists(), output)
        self.assertIn("removed project/feature", output)
        return output

    # What goes

    def test_removes_merged_worktree_and_keeps_branch(self):
        head = self.git("rev-parse", "feature")
        self.assert_removed()
        self.assertEqual(self.git("rev-parse", "feature"), head)
        self.assertNotIn("feature", self.git("worktree", "list"))

    def test_only_reports_by_default(self):
        output = self.run_script()
        self.assertTrue(self.worktree.exists())
        self.assertRegex(output, r"remove +\S+ +0 #1 merged 20d +project/feature\n")
        self.assertIn("1 can go", output)
        self.assertIn("Nothing was removed", output)

    def test_restorable_files_do_not_matter(self):
        for name in ("node_modules/a/.env", ".venv/bin/x", "sub/node_modules/b"):
            (self.worktree / name).parent.mkdir(parents=True)
            (self.worktree / name).write_text("x")
        (self.worktree / "result").symlink_to("/nix/store/something")
        self.assert_removed()

    def write_docs(self, first_line):
        docs = self.worktree / "api/docs"
        docs.mkdir(parents=True, exist_ok=True)
        (docs / "docs.go").write_text(f"{first_line}\npackage docs\n")
        for name in ("swagger.json", "swagger.yaml"):
            (docs / name).write_text("{}")
        return docs

    def test_built_programs_and_generated_docs_do_not_matter(self):
        (self.worktree / ".cache/bin").mkdir(parents=True)
        (self.worktree / ".cache/bin/swag").write_text("x")
        self.write_docs("// Package docs GENERATED BY SWAG; DO NOT EDIT")
        self.assert_removed()

    def test_keeps_notes_in_cache(self):
        (self.worktree / ".cache/bin").mkdir(parents=True)
        (self.worktree / ".cache/bin/swag").write_text("x")
        (self.worktree / ".cache/notes.md").write_text("x")
        self.assert_kept("ignored files: .cache")

    def test_keeps_docs_that_are_not_only_generated(self):
        self.write_docs("// Written by hand")
        self.assert_kept("ignored files: api/docs")
        docs = self.write_docs("// Package docs GENERATED BY SWAG; DO NOT EDIT")
        (docs / "notes.md").write_text("x")
        self.assert_kept("ignored files: api/docs")

    def test_removes_archived_and_unknown_threads(self):
        self.threads = [self.thread(settledAt=None, archived=date(20))]
        self.assert_removed()
        self.worktree = self.add_worktree("other")
        self.pulls.append(self.pull(2, "other"))
        self.threads = []
        self.run_script("--remove")
        self.assertFalse(self.worktree.exists())

    def test_removes_only_what_passes(self):
        other = self.add_worktree("other")
        self.assert_removed()
        self.assertTrue(other.exists())

    def test_succeeds_without_worktree_folder(self):
        shutil.rmtree(self.root)
        self.assertIn("No worktrees", self.run_script("--remove", threads=False))

    # Pull requests and commits

    def test_keeps_recent_merge(self):
        self.pulls = [self.pull(1, "feature", days=13)]
        self.assert_kept("#1 was merged less than 14 days ago")

    def test_keeps_without_merged_pull_request(self):
        self.pulls = []
        self.assert_kept("no pull request for its branch")
        self.pulls = [self.pull(1, "feature", state="CLOSED")]
        self.assert_kept("closed without a merge")

    def test_keeps_same_commit_of_another_branch(self):
        self.pulls = [self.pull(1, "feature") | {"headRefName": "another"}]
        self.assert_kept("no pull request for its branch")

    def test_keeps_when_branch_has_another_open_pull_request(self):
        self.pulls.append(self.pull(2, "feature", state="OPEN"))
        self.assert_kept("pull request #2 is open")

    def test_keeps_commit_after_merge(self):
        self.commit(self.worktree, "later")
        self.assert_kept("HEAD is not the last commit of merged #1")

    def test_keeps_when_github_fails(self):
        self.data = {"gh_down": True}
        self.assert_kept("GitHub did not list example/project", code=1)
        self.data = {"incomplete": True}
        self.assert_kept("GitHub did not list example/project", code=1)

    def test_keeps_repository_outside_github(self):
        for url in ("https://codeberg.org/example/project", "git@gitlab.com:a/b.git"):
            self.git("remote", "set-url", "origin", url)
            self.assert_kept("no GitHub remote")

    def test_checks_again_before_removal(self):
        self.data = {"late_gh": [self.pull(2, "feature", state="OPEN")]}
        self.assert_kept("kept project/feature: pull request #2 is open")
        self.data = {"late_gh": "down"}
        self.assert_kept("kept project/feature: GitHub did not list")

    # Git state

    def test_keeps_uncommitted_changes(self):
        (self.worktree / "file").write_text("changed\n")
        self.assert_kept("1 uncommitted changes")
        self.git("add", "file", cwd=self.worktree)
        self.assert_kept("1 uncommitted changes")

    def test_keeps_untracked_file(self):
        (self.worktree / "notes").write_text("x")
        self.git("config", "status.showUntrackedFiles", "no")
        self.assert_kept("1 uncommitted changes")

    def test_keeps_unknown_ignored_files(self):
        for name in (".env", "data.sqlite", "cache/x"):
            file = self.worktree / name
            file.parent.mkdir(exist_ok=True)
            file.write_text("password")
            output = self.assert_kept(f"ignored files: {name.partition('/')[0]}")
            self.assertNotIn("password", output)
            file.unlink()

    def test_keeps_hidden_changes(self):
        for flag in ("assume-unchanged", "skip-worktree"):
            self.git("update-index", f"--{flag}", "file", cwd=self.worktree)
            (self.worktree / "file").write_text("hidden\n")
            self.assert_kept("Git is told to ignore changes")
            self.git("update-index", f"--no-{flag}", "file", cwd=self.worktree)

    def test_keeps_detached_head(self):
        self.git("checkout", "--quiet", "--detach", cwd=self.worktree)
        self.assert_kept("HEAD is detached")

    def test_keeps_locked_worktree(self):
        self.git("worktree", "lock", str(self.worktree))
        self.assert_kept("the worktree is locked")

    def test_keeps_unfinished_operations(self):
        directory = self.repository / ".git/worktrees/feature"
        for name in ("rebase-merge", "rebase-apply", "MERGE_HEAD", "CHERRY_PICK_HEAD"):
            (directory / name).mkdir()
            self.assert_kept(f"unfinished Git operation: {name}")
            (directory / name).rmdir()

    def test_keeps_stash_of_its_branch(self):
        (self.worktree / "file").write_text("stashed\n")
        self.git("stash", cwd=self.worktree)
        self.assert_kept("its branch has a stash")

    def test_ignores_stash_of_another_branch(self):
        (self.repository / "file").write_text("stashed\n")
        self.git("stash")
        self.assert_removed()

    def test_keeps_stash_of_unknown_origin(self):
        (self.repository / "file").write_text("stashed\n")
        self.git("stash", "store", "-m", "mine", self.git("stash", "create"))
        self.assert_kept("stash of unknown origin")

    def test_keeps_commits_only_in_log_of_head(self):
        self.git("checkout", "--quiet", "--detach", cwd=self.worktree)
        self.commit(self.worktree, "loose")
        self.git("checkout", "--quiet", "feature", cwd=self.worktree)
        self.assert_kept("1 commits are only in the log of HEAD")

    def test_amended_commit_does_not_matter(self):
        self.git("commit", "--amend", "--quiet", "-m", "better", cwd=self.worktree)
        self.pulls = [self.pull(1, "feature")]
        self.assert_removed()

    def test_keeps_private_refs(self):
        self.git("update-ref", "refs/worktree/mine", "HEAD", cwd=self.worktree)
        self.assert_kept("refs that exist only in this worktree")

    def test_keeps_submodule(self):
        library = self.home / "code/library"
        self.git("clone", "--quiet", str(self.repository), str(library))
        self.git("submodule", "--quiet", "add", str(library), "lib", cwd=self.worktree)
        self.git("commit", "--quiet", "-m", "submodule", cwd=self.worktree)
        self.pulls = [self.pull(1, "feature")]
        self.assert_kept("it has a checked out submodule")

    def test_keeps_nested_repository(self):
        nested = self.worktree / "node_modules/package"
        self.git("init", "--quiet", str(nested))
        self.assert_kept("nested repository at node_modules/package/.git")

    def test_keeps_folders_that_are_not_worktrees(self):
        plain = self.root / "project/plain"
        plain.mkdir()
        clone = self.root / "project/clone"
        self.git("clone", "--quiet", str(self.repository), str(clone))
        link = self.root / "project/link"
        link.symlink_to(self.repository)
        output = self.run_script("--remove")
        for path in (plain, clone, link):
            self.assertTrue(path.exists())
            self.assertIn(f"project/{path.name}: not a Git worktree", output)

    def test_keeps_moved_worktree(self):
        moved = self.worktree.with_name("moved")
        self.worktree.rename(moved)
        self.worktree = moved
        self.assert_kept("not a registered Git worktree")

    # Use by something else

    def hold(self, code, cwd=None, **variables):
        process = subprocess.Popen(
            [sys.executable, "-c", f"{code}; print(flush=True); input()"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            env=self.env | {name: str(value) for name, value in variables.items()},
            cwd=cwd,
        )
        self.addCleanup(process.communicate, b"\n")
        process.stdout.readline()

    def test_keeps_working_directory_of_process(self):
        self.hold("pass", cwd=self.worktree)
        self.assert_kept("used by process")

    def test_keeps_open_file(self):
        # The path must not appear in the arguments of the process.
        self.hold(
            "import os; f = open(os.environ['FILE'])", FILE=self.worktree / "file"
        )
        self.assert_kept("used by process")

    def test_keeps_when_a_process_hides(self):
        self.hold("import ctypes; ctypes.CDLL(None).prctl(4, 0)")
        self.assert_kept("cannot be inspected", code=1)

    def test_keeps_when_find_fails(self):
        find = self.fake / "find"
        find.write_text("#!/bin/sh\nexit 1\n")
        find.chmod(0o755)
        self.assert_kept("not checked: find returned nothing", code=1)

    def test_reports_failed_removal(self):
        real = shutil.which("git")
        git = self.fake / "git"
        git.write_text(
            f"#!{sys.executable}\nimport os, sys\n"
            "if 'remove' in sys.argv: sys.exit(1)\n"
            f"os.execv({real!r}, sys.argv)\n"
        )
        git.chmod(0o755)
        output = self.run_script("--remove", code=1)
        self.assertIn("failed to remove project/feature", output)
        self.assertTrue(self.worktree.exists())

    def test_keeps_containers(self):
        mount = {"Name": "/app", "Mounts": [{"Source": f"{self.worktree}/data"}]}
        key = "com.docker.compose.project.working_dir"
        compose = {"Name": "/app", "Config": {"Labels": {key: str(self.worktree)}}}
        project = {"Name": "/app", "Mounts": [{"Source": str(self.worktree.parent)}]}
        for container in (mount, compose, project):
            self.data = {"containers": [container]}
            self.assert_kept("used by container app")
        volume = {"Name": "data", "Options": {"device": str(self.worktree)}}
        self.data = {"volumes": [volume]}
        self.assert_kept("used by volume data")

    def test_keeps_when_docker_fails(self):
        self.data = {"docker_down": True}
        self.assert_kept("not checked: docker failed", code=1)

    def test_keeps_recent_activity(self):
        self.assert_kept("changed in the last 7 days", age=False)

    def test_keeps_links_from_home(self):
        link = self.home / ".pi/agent"
        link.parent.mkdir()
        # As Home Manager does it, through a second link.
        step = self.home.parent / "store"
        step.symlink_to(self.worktree / "file")
        link.symlink_to(step)
        self.assert_kept(".pi/agent points to it")

    def test_keeps_link_from_another_worktree(self):
        other = self.add_worktree("other")
        (other / "node_modules").symlink_to(self.worktree)
        self.assert_kept("project/other/node_modules points to it")

    def test_keeps_worktree_named_in_configuration(self):
        unit = self.home / ".config/systemd/user/app.service"
        unit.parent.mkdir(parents=True)
        unit.write_text(f"ExecStart={self.worktree}/run\n")
        self.assert_kept("app.service points to it")
        unit.unlink()
        self.git("config", "core.hooksPath", f"{self.worktree}/hooks")
        self.assert_kept(".git/config points to it")

    def test_keeps_folder_without_permission(self):
        locked = self.worktree / "node_modules/locked"
        locked.mkdir(parents=True)
        locked.chmod(0o555)
        self.addCleanup(lambda: locked.exists() and locked.chmod(0o755))
        self.assert_kept("no permission to delete node_modules/locked")

    # T3 Code

    def test_keeps_threads_in_use(self):
        for changes, reason in (
            ({"settledAt": None}, "is not settled"),
            ({"settledOverride": "active"}, "is not settled"),
            ({"pinnedAt": date(20)}, "is pinned"),
            ({"updated": date(6)}, "changed in the last 7 days"),
        ):
            self.threads = [self.thread(), self.thread(**changes)]
            self.assert_kept(f"its T3 Code thread {reason}")

    def test_keeps_sessions_tasks_and_projects(self):
        self.sessions = [("ready", str(self.worktree))]
        self.assert_kept("T3 Code session is open")
        self.sessions = [("stopped", str(self.worktree))]
        self.tasks = [("thread-0", "{}", 1)]
        self.assert_kept("a scheduled task uses its T3 Code thread")
        self.tasks = []
        self.projects = [str(self.worktree / "app")]
        self.assert_kept("it is a T3 Code project")

    def test_keeps_when_threads_are_unknown(self):
        self.assert_kept("T3 Code database is missing", code=1, threads=False)
        state = self.home / ".t3/userdata"
        state.mkdir()
        (state / "statev2.sqlite").write_text("broken")
        self.assert_kept("database cannot be read", code=1, threads=False)
        self.write_threads()
        old = time.time() - DAY
        os.utime(state / "statev2.sqlite", (old, old))
        (state / "statev3.sqlite").touch()
        self.assert_kept("statev3.sqlite is not supported", code=1, threads=False)


if __name__ == "__main__":
    unittest.main()
