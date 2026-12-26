"""Remove Docker images that no container has used for 30 days.

Docker does not record when an image was last used, so `track` notes which
images have containers and `clean` removes the ones not seen for 30 days.
Volumes, containers and networks are never touched.
"""

import argparse
import fcntl
import json
import os
import subprocess
import sys
import time
from pathlib import Path

DAY = 24 * 60 * 60
MAX_AGE = 30 * DAY
# Usage is unknown while tracking is down, so long gaps do not count as unused.
MAX_GAP = 2 * DAY


def docker(*args):
    return subprocess.run(
        ["docker", *args], check=True, stdout=subprocess.PIPE, text=True
    ).stdout


def used_images():
    containers = docker("ps", "--all", "--quiet", "--no-trunc").split()
    if not containers:
        return set()
    # A container removed since the listing makes inspect fail; the next run retries.
    return set(docker("inspect", "--format", "{{.Image}}", *containers).split())


def list_images():
    ids = sorted(set(docker("image", "ls", "--all", "--quiet", "--no-trunc").split()))
    if not ids:
        return {}
    images = json.loads(docker("image", "inspect", *ids))
    parents = {image.get("Parent") for image in images}
    # Untagged parents are build layers. Docker removes them with their last child.
    return {
        image["Id"]: (image.get("RepoTags") or [], image.get("RepoDigests") or [])
        for image in images
        if image.get("RepoTags")
        or image.get("RepoDigests")
        or image["Id"] not in parents
    }


def load(path):
    try:
        state = json.loads(path.read_text())
        return {
            "checked": float(state["checked"]),
            "seen": {image: float(seen) for image, seen in state["seen"].items()},
        }
    except FileNotFoundError:
        return None
    except (AttributeError, KeyError, TypeError, ValueError):
        # Starting over only delays removal.
        print(f"Ignoring unreadable state in {path}", file=sys.stderr)
        return None


def save(path, state):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n")
    temporary.replace(path)


def update(state, images, used, now):
    seen = state["seen"] if state else {}
    gap = now - state["checked"] if state else 0
    shift = gap if gap > MAX_GAP else 0
    return {
        "checked": now,
        "seen": {
            # New images start their 30 days now. A clock set back cannot leave
            # timestamps in the future.
            image: now if image in used else min(seen.get(image, now) + shift, now)
            for image in images
        },
    }


def has_multiple_references(tags, digests):
    # A tag and its digest in the same repository can be removed together.
    repositories = {tag.rpartition(":")[0] for tag in tags}
    repositories |= {digest.partition("@")[0] for digest in digests}
    return len(tags) > 1 or len(digests) > 1 or len(repositories) > 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["track", "clean"])
    parser.add_argument(
        "--dry-run", action="store_true", help="only print what clean would remove"
    )
    args = parser.parse_args()

    state_home = os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state"
    directory = Path(state_home) / "docker-image-cleanup"
    directory.mkdir(parents=True, exist_ok=True)
    path = directory / "last-used.json"

    with open(directory / "lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        now = time.time()
        # List images first: one that gets a container in between counts as used.
        images = list_images()
        state = update(load(path), images, used_images(), now)
        if not args.dry_run:
            save(path, state)
        if args.command == "track":
            return 0

        failed = False
        for image, seen in sorted(state["seen"].items(), key=lambda item: item[1]):
            if now - seen < MAX_AGE:
                continue
            tags, digests = images[image]
            if has_multiple_references(tags, digests):
                continue
            days = int((now - seen) / DAY)
            print(f"{', '.join(tags) or image}: unused for {days} days", flush=True)
            # Tags can move after inspect. Use only the ID and let Docker
            # refuse removal if a container or another tag appeared meanwhile.
            if args.dry_run:
                continue
            if subprocess.run(["docker", "image", "rm", image]).returncode:
                failed = True
        return int(failed)


if __name__ == "__main__":
    sys.exit(main())
