import json
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "nix/home/gws/services/docker-image-cleanup.py"
)
DAY = 24 * 60 * 60

FAKE_DOCKER = """#!{python}
import json, os, sys
root = os.environ["FAKE_DOCKER"]
data = json.load(open(root + "/data.json"))
args = sys.argv[1:]
with open(root + "/calls", "a") as calls:
    calls.write(" ".join(args) + "\\n")
if args[0] == "ps":
    print("\\n".join(data["containers"]))
elif args[0] == "inspect":
    print("\\n".join(data["containers"][name] for name in args[3:]))
elif args[:2] == ["image", "ls"]:
    if data.get("down"):
        sys.exit(1)
    print("\\n".join(image["Id"] for image in data["images"]))
elif args[:2] == ["image", "inspect"]:
    print(json.dumps(data["images"]))
elif args[:2] == ["image", "rm"]:
    sys.exit(data.get("rm", 0))
else:
    sys.exit("unexpected docker call: " + " ".join(args))
"""


def image(name, tags=(), digests=(), parent=""):
    return {
        "Id": name,
        "RepoTags": list(tags),
        "RepoDigests": list(digests),
        "Parent": parent,
    }


class DockerImageCleanupTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        fake = self.root / "docker"
        fake.write_text(FAKE_DOCKER.replace("{python}", sys.executable))
        fake.chmod(0o755)
        self.state = self.root / "state/docker-image-cleanup/last-used.json"

    def write_state(self, seen_days, checked_days=0):
        now = time.time()
        self.state.parent.mkdir(parents=True, exist_ok=True)
        self.state.write_text(
            json.dumps(
                {
                    "checked": now - checked_days * DAY,
                    "seen": {k: now - days * DAY for k, days in seen_days.items()},
                }
            )
        )

    def run_script(self, *args, images=(), containers=None, code=0, **data):
        data |= {"images": list(images), "containers": containers or {}}
        (self.root / "data.json").write_text(json.dumps(data))
        (self.root / "calls").write_text("")
        result = subprocess.run(
            [sys.executable, "-B", str(SCRIPT), *args],
            env={
                "PATH": str(self.root),
                "HOME": str(self.root),
                "XDG_STATE_HOME": str(self.root / "state"),
                "FAKE_DOCKER": str(self.root),
            },
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, code, result.stderr)
        calls = (self.root / "calls").read_text().splitlines()
        self.removed = [c for c in calls if c.startswith("image rm")]
        return result.stdout

    def age(self, name):
        return (time.time() - json.loads(self.state.read_text())["seen"][name]) / DAY

    def test_first_run_removes_nothing(self):
        self.run_script("clean", images=[image("a", ["a:1"])])
        self.assertEqual(self.removed, [])
        self.assertAlmostEqual(self.age("a"), 0, places=2)

    def test_removes_only_images_unused_for_30_days(self):
        self.write_state({"old": 31, "recent": 29, "used": 31, "two": 31})
        self.run_script(
            "clean",
            images=[
                image("old", ["old:1"]),
                image("recent", ["recent:1"]),
                image("used", ["used:1"]),
                image("two", ["x:1", "y:1"]),
            ],
            containers={"c": "used"},
        )
        self.assertCountEqual(self.removed, ["image rm old"])
        self.assertAlmostEqual(self.age("used"), 0, places=2)

    def test_skips_references_in_different_repositories(self):
        self.write_state({"one": 31, "both": 31, "digest": 31})
        self.run_script(
            "clean",
            images=[
                image("one", ["a:1"], ["a@sha256:1"]),
                image("both", ["host:5000/b:1"], ["c@sha256:2"]),
                image("digest", digests=["d@sha256:3"]),
            ],
        )
        self.assertCountEqual(
            self.removed,
            ["image rm one", "image rm digest"],
        )

    def test_never_targets_tags_that_could_move_after_inspect(self):
        self.write_state({"old": 31, "shared": 31, "digests": 31})
        images = [
            image("old", ["app:latest"]),
            image("shared", ["base:latest", "base:stable"]),
            image("digests", digests=["a@sha256:1", "a@sha256:2"]),
        ]
        preview = self.run_script("clean", "--dry-run", images=images)
        self.assertEqual(preview, "app:latest: unused for 31 days\n")
        self.assertEqual(self.removed, [])
        self.assertEqual(self.run_script("clean", images=images), preview)
        self.assertEqual(self.removed, ["image rm old"])

    def test_track_records_usage_without_removing(self):
        self.write_state({"old": 31, "used": 31, "gone": 5})
        self.run_script(
            "track",
            images=[image("old", ["old:1"]), image("used", ["used:1"])],
            containers={"c": "used"},
        )
        self.assertEqual(self.removed, [])
        self.assertAlmostEqual(self.age("old"), 31, places=2)
        self.assertAlmostEqual(self.age("used"), 0, places=2)
        self.assertNotIn("gone", json.loads(self.state.read_text())["seen"])

    def test_dry_run_changes_nothing(self):
        self.write_state({"old": 31})
        before = self.state.read_text()
        output = self.run_script("clean", "--dry-run", images=[image("old", ["old:1"])])
        self.assertIn("old:1", output)
        self.assertEqual(self.removed, [])
        self.assertEqual(self.state.read_text(), before)

    def test_untracked_time_does_not_count(self):
        self.write_state({"old": 45}, checked_days=40)
        self.run_script("clean", images=[image("old", ["old:1"])])
        self.assertEqual(self.removed, [])
        self.assertAlmostEqual(self.age("old"), 5, places=2)

    def test_skips_build_layers_but_not_dangling_images(self):
        self.write_state({"layer": 31, "dangling": 31})
        self.run_script(
            "clean", images=[image("layer"), image("dangling", parent="layer")]
        )
        self.assertEqual(self.removed, ["image rm dangling"])

    def test_unreadable_state_starts_over(self):
        self.write_state({})
        self.state.write_text("{broken")
        self.run_script("clean", images=[image("old", ["old:1"])])
        self.assertEqual(self.removed, [])

    def test_docker_failure_keeps_state(self):
        self.write_state({"old": 31})
        before = self.state.read_text()
        self.run_script("clean", down=True, code=1)
        self.assertEqual(self.state.read_text(), before)

    def test_failed_removal_is_reported(self):
        self.write_state({"old": 31})
        self.run_script("clean", images=[image("old", ["old:1"])], rm=1, code=1)


if __name__ == "__main__":
    unittest.main()
