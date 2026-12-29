import importlib.util
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "nix/scripts"
spec = importlib.util.spec_from_file_location("laptop_builds", SCRIPTS / "laptop-builds.py")
laptop_builds = importlib.util.module_from_spec(spec)
spec.loader.exec_module(laptop_builds)


def drv(name, *inputs, download=False, **env):
    output = {"path": f"{name}-out", **({"hash": "sha256-x"} if download else {})}
    return {
        "name": name,
        "env": {"version": "1", **env},
        "inputs": {"drvs": {f"{i}.drv": {"outputs": ["out"]} for i in inputs}},
        "outputs": {"out": output},
    }


class LaptopBuildsTests(unittest.TestCase):
    def setUp(self):
        self.graph = laptop_builds.load_graph({"derivations": {f"{d['name']}.drv": d for d in (
            drv("system", "app", "lib"),
            drv("app", "compiler", "source", "lib"),
            drv("compiler", "llvm"),
            drv("source", "curl", download=True),
            drv("lib", "llvm"),
            drv("llvm"),
            drv("curl"),
        )}})

    def builds(self, cached, published=()):
        found = {f"{name}-out" for name in cached}
        return set(laptop_builds.local_builds(
            self.graph, "system.drv", {f"{name}.drv" for name in published}, lambda paths: paths & found))

    def test_reports_the_build_inputs_of_an_uncached_package(self):
        self.assertEqual(self.builds(["lib", "llvm"]),
                         {"system.drv", "app.drv", "compiler.drv", "source.drv"})

    def test_stops_at_cached_and_published_packages(self):
        self.assertEqual(self.builds(["lib", "app"]), {"system.drv"})
        self.assertEqual(self.builds(["lib"], published=["app"]), {"system.drv"})

    def test_only_versioned_builds_count_as_packages(self):
        attrs = {
            "package": {}, "wrapper": {"preferLocalBuild": "1"},
            "text": {"allowSubstitutes": ""}, "file": {"version": ""},
        }
        graph = laptop_builds.load_graph({f"/nix/store/{n}.drv": drv(n, **a) for n, a in attrs.items()}
                                         | {"src.drv": drv("src", download=True)})
        self.assertEqual([name for name in graph if laptop_builds.is_package(graph[name])], ["package.drv"])

    def test_package_names_have_no_version(self):
        name = laptop_builds.package_name
        self.assertEqual(name({"name": "python3-3.14-for-wheels", "attrs": {"version": "3.14"}}), "python3-for-wheels")
        self.assertEqual(name({"name": "x-1", "attrs": {"pname": "app", "version": "1"}}), "app")

    def test_reads_structured_attributes_and_the_older_format(self):
        old = {
            "name": "app-2", "env": {"__json": json.dumps({"pname": "app", "version": "2"})},
            "inputDrvs": {"/nix/store/lib.drv": {"outputs": ["dev"]}},
            "outputs": {"out": {"path": "/nix/store/app-out"}},
        }
        graph = laptop_builds.load_graph({"/nix/store/app.drv": old})
        self.assertEqual(graph["app.drv"]["attrs"]["pname"], "app")
        self.assertEqual(graph["app.drv"]["inputs"], {"lib.drv": ["dev"]})
        self.assertEqual(graph["app.drv"]["outputs"], {"out": "app-out"})

    def test_no_package_is_both_published_and_allowed(self):
        published = json.loads((SCRIPTS / "cached-packages.json").read_text())
        allowed = json.loads((SCRIPTS / "local-builds.json").read_text())
        self.assertEqual(set(published) & set(allowed), set())


if __name__ == "__main__":
    unittest.main()
