"""Check how make chooses a configuration, and what it runs on NixOS.

nix, sudo and nixos-rebuild are replaced with scripts that log their arguments.
tests/bootstrap/run.sh covers the real commands on Arch.
"""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
DETECT = ROOT / "scripts/detect-configuration.sh"


class MachineTestCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.bin = self.root / "bin"
        self.log = self.root / "calls"
        self.log.touch()
        for directory in ("bin", "etc", "run", "home", "nix/var/nix/profiles"):
            (self.root / directory).mkdir(parents=True, exist_ok=True)
        self.env = {
            "PATH": f"{self.bin}:{os.environ['PATH']}",
            "HOME": str(self.root / "home"),
            "DOTFILES_TEST_ROOT": str(self.root),
            "TMPDIR": str(self.root),
        }

    def system(self, os_release, hostname=None):
        (self.root / "etc/os-release").write_text(os_release)
        if hostname:
            (self.root / "etc/hostname").write_text(hostname + "\n")

    def nixos(self, hostname="gklaptop"):
        self.system("ID=nixos\n", hostname)
        (self.root / "etc/NIXOS").touch()
        for number in (1, 2, 10):
            (self.root / f"generation-{number}").mkdir()
            link = self.root / f"nix/var/nix/profiles/system-{number}-link"
            link.symlink_to(self.root / f"generation-{number}")
        self.activate(10)
        self.command("nixos-rebuild", "")
        self.command("sudo", 'exec "$@"')
        self.nix("https://gakawarstone.cachix.org https://cache.nixos.org/")

    def nix(self, substituters):
        # nix build --out-link LINK creates the link, like the real one.
        self.command("nix", f'''
            [ "$1" != config ] || echo "{substituters}"
            while [ $# -gt 0 ]; do
                [ "$1" != --out-link ] || ln -s {self.root}/generation-1 "$2"
                shift
            done''')

    def activate(self, number):
        for link, target in (("nix/var/nix/profiles/system", f"system-{number}-link"),
                             ("run/current-system", self.root / f"generation-{number}")):
            (self.root / link).unlink(missing_ok=True)
            (self.root / link).symlink_to(target)

    def command(self, name, body):
        path = self.bin / name
        path.write_text(f'#!/bin/sh\necho "{name} $*" >> {self.log}\n{body}\n')
        path.chmod(0o755)

    def make(self, *arguments):
        return subprocess.run(["make", "-C", str(ROOT), *arguments], env=self.env,
                              capture_output=True, text=True)

    def calls(self, name):
        return [line for line in self.log.read_text().splitlines() if line.startswith(name + " ")]


class DetectionTests(MachineTestCase):
    def detect(self):
        return subprocess.run(["bash", str(DETECT)], env=self.env, capture_output=True, text=True)

    def test_known_machines(self):
        for os_release, hostname, expected in (
            ("ID=arch\n", "anything", "gws@arch"),
            ('ID=endeavouros\nID_LIKE="arch"\n', "anything", "gws@arch"),
            ("ID=nixos\n", "gklaptop", "gklaptop"),
            ("ID=nixos\n", "vm", "vm"),
        ):
            with self.subTest(os_release=os_release, hostname=hostname):
                self.system(os_release, hostname)
                result = self.detect()
                self.assertEqual((result.returncode, result.stdout), (0, expected + "\n"))

    def test_unknown_machines_stop_with_an_explanation(self):
        for os_release, hostname, message in (
            ("ID=ubuntu\nID_LIKE=debian\n", "gklaptop", "neither NixOS nor Arch"),
            ("ID=nixos\n", "nixos", "called 'nixos'"),
            ("ID=nixos\n", "../hosts", "no such host"),
        ):
            with self.subTest(os_release=os_release, hostname=hostname):
                self.system(os_release, hostname)
                result = self.detect()
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")
                self.assertIn(message, result.stderr)
                self.assertIn("CONFIGURATION=", result.stderr)
                for target in ("build", "switch", "rollback"):
                    self.assertNotEqual(self.make(target).returncode, 0)
        self.assertEqual(self.log.read_text(), "")


class NixosTests(MachineTestCase):
    limits = "--max-jobs 2 --cores 2"

    def test_switch_shows_changes_and_then_rebuilds(self):
        self.nixos()
        for arguments in ((), ("CONFIGURATION=gklaptop",)):
            with self.subTest(arguments=arguments):
                self.log.write_text("")
                result = self.make("switch", *arguments)
                self.assertEqual(result.returncode, 0, result.stderr)
                calls = self.log.read_text().splitlines()
                self.assertIn("nixpkgs#nvd -- diff", calls[2])
                self.assertEqual(calls[3:], [
                    f"sudo nixos-rebuild switch --flake .#gklaptop {self.limits}",
                    f"nixos-rebuild switch --flake .#gklaptop {self.limits}",
                ])

    def test_first_switch_builds_with_the_binary_cache(self):
        self.nixos()
        self.nix("https://cache.nixos.org/")
        result = self.make("switch")
        self.assertEqual(result.returncode, 0, result.stderr)
        build, switch = self.calls("sudo")
        self.assertTrue(build.startswith("sudo nix build "), build)
        self.assertIn(self.limits, build)
        settings = (ROOT / "nix/modules/system/base.nix").read_text()
        for option in ("extra-substituters", "extra-trusted-public-keys"):
            value = build.split(f"--option {option} ")[1].split()[0]
            self.assertIn(f'"{value}"', settings)
        self.assertEqual(switch, f"sudo nixos-rebuild switch --flake .#gklaptop {self.limits}")

    def test_build_keeps_the_result_link_and_limits(self):
        self.nixos()
        self.assertEqual(self.make("build").returncode, 0)
        self.assertEqual(self.calls("nix"), [
            "nix build --no-update-lock-file "
            f".#nixosConfigurations.gklaptop.config.system.build.toplevel {self.limits}"])

    def test_dry_run_applies_nothing(self):
        self.nixos()
        for target in ("switch", "rollback"):
            result = self.make(target, "DRY_RUN=1")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("nothing was applied", result.stdout)
        self.assertEqual(self.calls("sudo"), [])

    def test_failed_build_applies_nothing(self):
        self.nixos()
        self.command("nix", "exit 1")
        self.assertNotEqual(self.make("switch").returncode, 0)
        self.assertEqual(self.calls("sudo"), [])

    def test_only_successful_activation_restarts_the_running_panel(self):
        self.nixos()
        self.env["WAYLAND_DISPLAY"] = "test"
        self.command("qs", """if [ "$1" = list ]; then echo '[{"pid":42}]'; fi""")
        for action in ("switch", "rollback"):
            with self.subTest(action=action):
                self.log.write_text("")
                self.command("nixos-rebuild", "exit 1")
                self.assertNotEqual(self.make(action).returncode, 0)
                self.assertEqual(self.calls("qs"), [])
                self.command("nixos-rebuild", "")
                self.assertEqual(self.make(action, "DRY_RUN=1").returncode, 0)
                self.assertEqual(self.calls("qs"), [])
                result = self.make(action)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.calls("qs"), ["qs list --json", "qs kill", "qs --daemonize"])

    def test_rollback_selects_the_newest_earlier_generation(self):
        self.nixos()
        result = self.make("rollback")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Returning to generation 2.", result.stdout)
        self.assertEqual(self.calls("sudo"), ["sudo nixos-rebuild switch --rollback --no-reexec"])
        self.log.write_text("")
        self.activate(1)
        result = self.make("rollback")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("no earlier generation", result.stderr)
        self.assertEqual(self.log.read_text(), "")

    def test_placeholder_and_foreign_configurations_are_refused(self):
        self.nixos("vm")
        self.assertIn("Replace the placeholder", self.make("switch").stdout)
        self.assertIn("standalone Home Manager", self.make("switch", "CONFIGURATION=gws@arch").stderr)
        (self.root / "etc/NIXOS").unlink()
        self.assertIn("does not run NixOS", self.make("switch", "CONFIGURATION=gklaptop").stderr)
        self.assertIn("not a NixOS host", self.make("-C", "nix", "test", "CONFIGURATION=gws@arch").stdout)
        self.assertEqual(self.log.read_text(), "")


if __name__ == "__main__":
    unittest.main()
