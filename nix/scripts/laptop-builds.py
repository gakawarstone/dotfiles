#!/usr/bin/env python3
"""Fails if the laptop would have to build a package that no binary cache has.

Walks from the system to its inputs and stops at everything a cache can serve.
Nothing is built, and the local store does not affect the result.

Packages in cached-packages.json count as cached, because CI publishes them.
local-builds.json lists the packages that the laptop may build, with the reason.
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
ROOT = SCRIPTS.parents[1]
SYSTEM = ".#nixosConfigurations.gklaptop.config.system.build.toplevel"
CACHES = ["https://cache.nixos.org", "https://gakawarstone.cachix.org"]


def base(path):
    return path.rsplit("/", 1)[-1]


def load_graph(data):
    """Accepts the formats from before and after Nix 2.33."""
    graph = {}
    for path, drv in data.get("derivations", data).items():
        inputs = drv["inputs"]["drvs"] if "inputs" in drv else drv["inputDrvs"]
        attrs = drv.get("structuredAttrs") or drv["env"]
        if "__json" in attrs:
            attrs = json.loads(attrs["__json"])
        graph[base(path)] = {
            "name": drv["name"],
            "attrs": attrs,
            "inputs": {
                base(name): value["outputs"] if isinstance(value, dict) else value
                for name, value in inputs.items()
            },
            "outputs": {name: base(out.get("path") or "") for name, out in drv["outputs"].items()},
            "download": any("hash" in out for out in drv["outputs"].values()),
        }
    return graph


def enabled(value):
    return value is True or value == "1"


def is_package(drv):
    """Leaves out downloads and the many small files that Nix always writes locally."""
    attrs = drv["attrs"]
    return (
        not drv["download"]
        and bool(attrs.get("version"))
        and not enabled(attrs.get("preferLocalBuild"))
        and attrs.get("allowSubstitutes") not in (False, "")
    )


def package_name(drv):
    """Without the version, so that an entry in local-builds.json survives updates."""
    return drv["attrs"].get("pname") or drv["name"].replace(f"-{drv['attrs']['version']}", "")


def query(cache, paths):
    """Returns the store paths that one cache has."""
    if not paths:
        return set()
    config = "".join(f'url = "{cache}/{path[:32]}.narinfo"\noutput = "{os.devnull}"\n' for path in paths)
    result = subprocess.run(
        ["curl", "--silent", "--show-error", "--retry", "3", "--max-time", "30", "--fail-early",
         "--parallel", "--parallel-max", "40", "--write-out", "%{urlnum} %{http_code}\n", "--config", "-"],
        input=config, text=True, stdout=subprocess.PIPE, check=True,
    )
    found = set()
    for line in result.stdout.splitlines():
        index, status = line.split()
        if status == "200":
            found.add(paths[int(index)])
        elif status != "404":
            sys.exit(f"Cannot look up {paths[int(index)]} in {cache}: HTTP {status}.")
    return found


def lookup(paths):
    missing = sorted(paths)
    found = set()
    for cache in CACHES:
        found |= query(cache, missing)
        missing = [path for path in missing if path not in found]
    return found


def local_builds(graph, root, published, lookup=lookup):
    """Returns the derivations that a machine with an empty store has to build."""
    builds = []
    seen = set()
    wanted = {(root, output) for output in graph[root]["outputs"]}
    while wanted:
        seen |= wanted
        found = lookup({path for drv, output in wanted if (path := graph[drv]["outputs"][output])})
        missing = {drv for drv, output in wanted if graph[drv]["outputs"][output] not in found}
        wanted = set()
        for name in sorted(missing - published - set(builds)):
            builds.append(name)
            # The inputs of a download are tools such as curl, not packages.
            if not graph[name]["download"]:
                wanted |= {(drv, output) for drv, outputs in graph[name]["inputs"].items() for output in outputs}
        wanted -= seen
    return builds


def nix(*args):
    return json.loads(subprocess.run(["nix", *args], cwd=ROOT, stdout=subprocess.PIPE, check=True).stdout)


def main():
    packages = json.loads((SCRIPTS / "cached-packages.json").read_text())
    names = " ".join(json.dumps(name) for name in packages)
    with ThreadPoolExecutor() as pool:
        system = pool.submit(nix, "eval", "--json", "--no-update-lock-file", f"{SYSTEM}.drvPath")
        published = pool.submit(nix, "eval", "--json", "--no-update-lock-file", ".#packages.x86_64-linux",
                                "--apply", f"packages: map (name: packages.${{name}}.drvPath) [ {names} ]")
        system, published = system.result(), published.result()
    graph = load_graph(nix("derivation", "show", "--recursive", system))
    root, published = base(system), {base(path) for path in published}
    allowed = json.loads((SCRIPTS / "local-builds.json").read_text())
    names = {}
    for drv in local_builds(graph, root, published):
        if is_package(graph[drv]):
            names.setdefault(package_name(graph[drv]), set()).add(graph[drv]["name"])

    for name in sorted(allowed.keys() - names.keys()):
        print(f"::notice::{name} is in local-builds.json, but the laptop does not build it.")
    unexpected = sorted(names.keys() - allowed.keys())
    if not unexpected:
        print(f"No unexpected builds on the laptop. Expected: {', '.join(sorted(names)) or 'none'}.")
        return
    for name in unexpected:
        print(f"::error::The laptop would have to build {', '.join(sorted(names[name]))}: no binary cache has it.")
    print("Add each package to `packages` in flake.nix and to nix/scripts/cached-packages.json,")
    print("or to nix/scripts/local-builds.json with the reason why the laptop may build it.")
    sys.exit(1)


if __name__ == "__main__":
    main()
