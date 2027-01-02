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


class MigrationTests(MachineTestCase):
    def test_switch_follows_installed_layout(self):
        self.nixos()
        self.assertNotEqual(self.make("switch", "CONFIGURATION=gklaptop-full-disk").returncode, 0)
        (self.root / "etc/dotfiles").mkdir()
        (self.root / "etc/dotfiles/full-disk").touch()
        self.assertNotEqual(self.make("switch", "CONFIGURATION=gklaptop").returncode, 0)
        self.assertNotEqual(self.make("rollback").returncode, 0)
        self.assertFalse(self.calls("sudo"))
        result = self.make("switch")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(".#gklaptop-full-disk", self.calls("sudo")[0])


class HomeRollbackTests(MachineTestCase):
    def test_missing_profile_has_no_earlier_generation(self):
        self.system("ID=arch\n")
        profile = self.root / "home/.local/state/nix/profiles/home-manager"
        profile.parent.mkdir(parents=True)
        result = self.make("rollback")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f"no earlier generation of {profile}", result.stderr)

        profile.symlink_to("home-manager-1-link")
        result = self.make("rollback")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Invalid generation link", result.stderr)


class CleanTests(MachineTestCase):
    def setUp(self):
        super().setUp()
        self.command("pgrep", "exit 1")
        self.command("sudo", 'exec "$@"')
        self.command("nix-env", "")
        self.command("nix-collect-garbage", "")
        self.command("nix", "")

    def test_system_keeps_current_and_nearest_previous_across_gaps(self):
        self.nixos()
        profile = self.root / "nix/var/nix/profiles/system"
        cache = self.root / "home/.cache/uv"
        cache.mkdir(parents=True)
        result = self.make("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse(cache.exists())
        self.assertEqual(self.calls("sudo"), [
            f"sudo nix-env --profile {profile} --delete-generations 1",
            "sudo nix-collect-garbage", "sudo nix store optimise"])

    def test_rolled_back_home_profile_discards_newer_generations_as_user(self):
        self.system("ID=arch\n")
        self.command("id", "echo tester")
        self.env["XDG_STATE_HOME"] = str(self.root / "state")
        for directory in ("nix/var/nix/profiles/per-user/tester", "state/nix/profiles"):
            with self.subTest(directory=directory):
                self.log.write_text("")
                profile = self.root / directory / "home-manager"
                profile.parent.mkdir(parents=True)
                for number in (1, 4, 10, 15):
                    profile.with_name(f"home-manager-{number}-link").symlink_to(self.root)
                profile.symlink_to("home-manager-10-link")
                result = self.make("clean")
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.calls("nix-env"), [
                    f"nix-env --profile {profile} --delete-generations 1 15"])
                self.assertEqual(self.calls("sudo"), [
                    "sudo nix-collect-garbage", "sudo nix store optimise"])

    def test_home_cleanup_keeps_only_the_current_package_profile(self):
        self.system("ID=arch\n")
        profiles = self.root / "home/.local/state/nix/profiles"
        profiles.mkdir(parents=True)
        for name, numbers in (("home-manager", (1, 2)), ("profile", (6, 7))):
            for number in numbers:
                (profiles / f"{name}-{number}-link").symlink_to(self.root)
            (profiles / name).symlink_to(f"{name}-{numbers[-1]}-link")
        result = self.make("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls("nix-env"), [
            f"nix-env --profile {profiles}/profile --delete-generations old"])

    def test_oldest_generation_has_no_rollback(self):
        self.nixos()
        self.activate(1)
        profile = self.root / "nix/var/nix/profiles/system"
        result = self.make("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls("nix-env"), [
            f"nix-env --profile {profile} --delete-generations 10 2"])

    def test_two_generations_need_no_deletion(self):
        self.nixos()
        (self.root / "nix/var/nix/profiles/system-1-link").unlink()
        result = self.make("clean")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls("nix-env"), [])
        self.assertEqual(self.calls("sudo"), [
            "sudo nix-collect-garbage", "sudo nix store optimise"])

    def test_broken_profile_stops_before_garbage_collection(self):
        self.nixos()
        self.activate(3)
        self.assertNotEqual(self.make("clean").returncode, 0)
        self.assertEqual(self.calls("sudo"), [])


class DetectionTests(MachineTestCase):
    def detect(self):
        return subprocess.run(["bash", str(DETECT)], env=self.env, capture_output=True, text=True)

    def test_known_machines(self):
        for os_release, hostname, expected in (
            ("ID=arch\n", "anything", "gws@arch"),
            ('ID=endeavouros\nID_LIKE="arch"\n', "anything", "gws@arch"),
            ("ID=nixos\n", "gklaptop", "gklaptop"),
            ("ID=nixos\n", "gkpc", "gkpc"),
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

    def panel(self, running_polls):
        """qs reports a running panel for the given number of polls."""
        self.env["WAYLAND_DISPLAY"] = "wayland-test"
        polls = self.root / "polls"
        polls.write_text("0")
        self.command("sleep", "")
        self.command("systemd-run", "")
        self.command("qs", f'''
            [ "$1" = list ] || exit 0
            count=$(cat {polls})
            echo $((count + 1)) > {polls}
            [ "$count" -ge {running_polls} ] || echo '[{{"pid": 1}}]\'''')

    def test_panel_restarts_only_after_the_old_one_stops(self):
        self.nixos()
        self.panel(running_polls=3)
        result = self.make("switch")
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = [line for line in self.log.read_text().splitlines() if line.startswith(("qs ", "systemd-run "))]
        self.assertEqual(calls, [
            "qs list --json", "qs kill", "qs list --json", "qs list --json", "qs list --json",
            "systemd-run --user --collect --service-type=exec --property=Restart=on-failure "
            f"--setenv=XDG_SESSION_TYPE=wayland {self.bin}/qs --no-duplicate",
        ])

    def test_panel_that_does_not_run_or_stop_is_not_started(self):
        self.nixos()
        self.panel(running_polls=0)
        self.assertEqual(self.make("switch").returncode, 0)
        self.assertEqual(self.calls("qs"), ["qs list --json"])
        self.panel(running_polls=1000)
        result = self.make("switch")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("did not stop", result.stderr)
        self.assertEqual(self.calls("systemd-run"), [])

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
        for action in ("switch", "rollback"):
            with self.subTest(action=action):
                self.log.write_text("")
                self.panel(running_polls=1)
                self.command("nixos-rebuild", "exit 1")
                self.assertNotEqual(self.make(action).returncode, 0)
                self.command("nixos-rebuild", "")
                self.assertEqual(self.make(action, "DRY_RUN=1").returncode, 0)
                self.assertEqual(self.calls("qs"), [])
                result = self.make(action)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.calls("qs"), ["qs list --json", "qs kill", "qs list --json"])
                self.assertEqual(len(self.calls("systemd-run")), 1)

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
