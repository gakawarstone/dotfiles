"""Run with python3 -m unittest discover -s scripts -p 'test_hsfl_vpn.py'."""

import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "hsfl_vpn", Path(__file__).with_name("hsfl-vpn.py")
)
vpn = importlib.util.module_from_spec(spec)
spec.loader.exec_module(vpn)

AUTH = (
    "COOKIE='session-secret'\nCONNECT_URL='https://vpn.hs-flensburg.de/group'\n"
    "FINGERPRINT='sha256:certificate'\nRESOLVE='vpn.hs-flensburg.de:192.0.2.1'\n"
)


class VpnTests(unittest.TestCase):
    def test_login_uses_installed_foot_and_the_same_python_interpreter(self):
        with patch.object(vpn.shutil, "which", side_effect=lambda cmd: "/bin/foot" if cmd == "foot" else None), \
                patch.object(vpn.subprocess, "run") as run:
            vpn.launch_terminal("connect")
            run.assert_called_once_with(
                ["/bin/foot", "--title", vpn.PROFILE, "-e", vpn.sys.executable,
                 str(Path(vpn.__file__).resolve()), "connect"], check=True,
            )

    def test_login_falls_back_to_kitty(self):
        with patch.object(vpn.shutil, "which", side_effect=lambda cmd: "/bin/kitty" if cmd == "kitty" else None), \
                patch.object(vpn.subprocess, "run") as run:
            vpn.launch_terminal("install")
            command = run.call_args.args[0]
            self.assertEqual(command[0], "/bin/kitty")
            self.assertEqual(command[-1], "install")

    def test_missing_terminal_is_reported_without_starting_a_login(self):
        with patch.object(vpn.shutil, "which", return_value=None), \
                patch.object(vpn.subprocess, "run") as run:
            with self.assertRaisesRegex(RuntimeError, "No login terminal found"):
                vpn.launch_terminal("connect")
            run.assert_not_called()

    def test_support_detects_nixos_and_arch_plugins(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for relative in ("run/current-system/sw/lib", "usr/lib", "usr/lib64"):
                directory = root / relative / "NetworkManager/VPN"
                directory.mkdir(parents=True)
                with self.subTest(path=relative), \
                        patch.object(vpn, "PLUGIN_DIRS", (directory,)), \
                        patch.object(vpn.shutil, "which", return_value="/bin/tool"):
                    self.assertFalse(vpn.support_available())
                    (directory / "nm-openconnect-service.name").touch()
                    self.assertTrue(vpn.support_available())
                    for missing in ("nmcli", "openconnect"):
                        with patch.object(vpn.shutil, "which", side_effect=lambda cmd: None if cmd == missing else "/bin/tool"):
                            self.assertFalse(vpn.support_available())

    def test_nixos_setup_takes_precedence_over_pacman_on_path(self):
        with patch.object(vpn.Path, "exists", return_value=True), \
                patch.object(vpn.shutil, "which", return_value="/bin/pacman"):
            self.assertEqual(vpn.setup_method(), "nixos")

    def test_missing_nixos_support_never_runs_a_package_manager(self):
        with patch.object(vpn, "support_available", return_value=False), \
                patch.object(vpn, "setup_method", return_value="nixos"), \
                patch.object(vpn.subprocess, "run") as run:
            with self.assertRaisesRegex(RuntimeError, "nixos-rebuild switch"):
                vpn.install_support()
            run.assert_not_called()

    def test_install_is_a_noop_when_support_is_present(self):
        with patch.object(vpn, "support_available", return_value=True), \
                patch.object(vpn.subprocess, "run") as run:
            vpn.install_support()
            run.assert_not_called()

    def test_arch_install_preserves_existing_workflow(self):
        with patch.object(vpn, "support_available", return_value=False), \
                patch.object(vpn, "setup_method", return_value="arch"), \
                patch.object(vpn.subprocess, "run") as run:
            vpn.install_support()
            run.assert_called_once_with(
                ["sudo", "pacman", "-S", "--needed", "openconnect",
                 "networkmanager-vpn-plugin-openconnect"], check=True,
            )

    def test_status_reports_ready_without_a_vpn_profile(self):
        with patch.object(vpn, "support_available", return_value=True), \
                patch.object(vpn, "setup_method", return_value="nixos"), \
                patch.object(vpn, "nmcli", return_value="running"), \
                patch.object(vpn, "profile_uuid", return_value=None):
            self.assertEqual(vpn.status(), {"ready": True, "setup": "nixos", "state": "disconnected"})

    def test_stopped_service_does_not_look_like_missing_support(self):
        with patch.object(vpn, "support_available", return_value=True), \
                patch.object(vpn, "nmcli", return_value="not running"), \
                patch.object(vpn, "profile_uuid") as profile:
            result = vpn.status()
            self.assertTrue(result["ready"])
            self.assertEqual(result["state"], "unavailable")
            self.assertIn("Start NetworkManager.service", result["error"])
            profile.assert_not_called()

    def test_nmcli_failure_keeps_the_diagnostic_in_status(self):
        with patch.object(vpn.subprocess, "check_output", side_effect=subprocess.CalledProcessError(
            8, ["nmcli"], stderr="Error: NetworkManager is not running.\n"
        )):
            result = vpn.status()
            self.assertEqual(result["state"], "unavailable")
            self.assertEqual(result["error"], "Error: NetworkManager is not running.")

    def test_auth_is_parsed_without_evaluating_shell(self):
        result = vpn.parse_auth(AUTH.replace("session-secret", "$(touch /tmp/no);`id`"))
        self.assertEqual(result["COOKIE"], "$(touch /tmp/no);`id`")

    def test_incomplete_or_multiline_secrets_are_rejected(self):
        for output in ("COOKIE='only-a-cookie'", AUTH.replace("session-secret", "one\rsecond")):
            with self.subTest(output=output), self.assertRaises(RuntimeError):
                vpn.parse_auth(output)

    def test_profile_lookup_uses_uuid_and_checks_vpn_type(self):
        with patch.object(vpn, "nmcli", side_effect=[
            "other:802-3-ethernet\nvpn-id:vpn", vpn.PROFILE, vpn.SERVICE,
        ]):
            self.assertEqual(vpn.profile_uuid(), "vpn-id")
        with patch.object(vpn, "nmcli", side_effect=[
            "vpn-id:vpn", vpn.PROFILE, "org.freedesktop.NetworkManager.openvpn",
        ]), self.assertRaises(RuntimeError):
            vpn.profile_uuid()

    def test_profile_creation_disables_saved_secrets_and_autoconnect(self):
        with patch.object(vpn, "profile_uuid", side_effect=[None, "vpn-id"]), \
                patch.object(vpn, "nmcli") as nmcli:
            self.assertEqual(vpn.ensure_profile(), "vpn-id")
        args = nmcli.call_args.args
        self.assertEqual(args[args.index("connection.permissions") + 1], "")
        self.assertEqual(args[args.index("connection.autoconnect") + 1], "no")
        data = args[args.index("vpn.data") + 1]
        self.assertIn("mtu=1280", data)
        self.assertIn("disable_udp=yes", data)
        for secret in ("cookie", "gateway", "gwcert", "resolve"):
            self.assertIn(f"{secret}-flags=2", data)

    def test_existing_private_profile_is_repaired_before_login(self):
        with patch.object(vpn, "profile_uuid", return_value="vpn-id"), \
                patch.object(vpn, "setup_method", return_value="nixos"), \
                patch.object(vpn, "nmcli", return_value="user:gws") as nmcli:
            self.assertEqual(vpn.ensure_profile(), "vpn-id")
        self.assertEqual(nmcli.call_count, 3)
        nmcli.assert_any_call(
            "connection", "modify", "uuid", "vpn-id", "connection.permissions", ""
        )
        nmcli.assert_called_with("connection", "modify", "uuid", "vpn-id", "+vpn.data", "mtu=1280,disable_udp=yes")

    def test_existing_shared_profile_gets_transport_settings_without_replacing_other_settings(self):
        with patch.object(vpn, "profile_uuid", return_value="vpn-id"), \
                patch.object(vpn, "setup_method", return_value="nixos"), \
                patch.object(vpn, "nmcli", return_value="") as nmcli:
            self.assertEqual(vpn.ensure_profile(), "vpn-id")
        self.assertEqual(nmcli.call_count, 2)
        nmcli.assert_any_call(
            "-g", "connection.permissions", "connection", "show", "uuid", "vpn-id"
        )
        nmcli.assert_called_with("connection", "modify", "uuid", "vpn-id", "+vpn.data", "mtu=1280,disable_udp=yes")

    def test_only_arch_limits_the_tunnel_to_the_university_network(self):
        routing = ("ipv4.routes", "193.175.176.0/20", "ipv4.never-default", "yes",
                   "ipv6.never-default", "yes")
        for uuids in ([None, "vpn-id"], ["vpn-id"]):
            for setup in ("arch", "nixos"):
                with self.subTest(uuids=uuids, setup=setup), \
                        patch.object(vpn, "profile_uuid", side_effect=uuids), \
                        patch.object(vpn, "setup_method", return_value=setup), \
                        patch.object(vpn, "nmcli", return_value="") as nmcli:
                    vpn.ensure_profile()
                    args = nmcli.call_args.args
                    if setup == "arch":
                        self.assertEqual(args[-len(routing):], routing)
                    else:
                        self.assertNotIn("ipv4.routes", args)
                        self.assertNotIn("ipv4.never-default", args)

    def test_connection_status_tracks_only_our_uuid(self):
        with patch.object(vpn, "nmcli", return_value="other:activated\nvpn-id:activating"):
            self.assertEqual(vpn.connection_state("vpn-id"), "connecting")
        with patch.object(vpn, "nmcli", return_value="other:activated"):
            self.assertEqual(vpn.connection_state("vpn-id"), "disconnected")

    def test_cookie_goes_through_stdin_and_keeps_redirect_and_resolve(self):
        with patch.object(vpn, "support_available", return_value=True), \
                patch.object(vpn, "ensure_profile", return_value="vpn-id"), \
                patch.object(vpn, "connection_state", return_value="disconnected"), \
                patch.object(vpn.subprocess, "run") as run:
            run.return_value.stdout = AUTH
            vpn.connect()
        auth_call, activate_call = run.call_args_list
        self.assertIn("--authgroup=HSFL-Studierende", auth_call.args[0])
        self.assertNotIn("session-secret", " ".join(activate_call.args[0]))
        secrets = activate_call.kwargs["input"]
        self.assertIn("vpn.secrets.cookie:session-secret\n", secrets)
        self.assertIn("vpn.secrets.gateway:https://vpn.hs-flensburg.de/group\n", secrets)
        self.assertIn("vpn.secrets.resolve:vpn.hs-flensburg.de:192.0.2.1\n", secrets)
        self.assertIn("/dev/stdin", activate_call.args[0])

    def test_failed_login_does_not_activate_a_tunnel(self):
        with patch.object(vpn, "support_available", return_value=True), \
                patch.object(vpn, "ensure_profile", return_value="vpn-id"), \
                patch.object(vpn, "connection_state", return_value="disconnected"), \
                patch.object(vpn.subprocess, "run") as run:
            run.side_effect = subprocess.CalledProcessError(1, ["openconnect"])
            with self.assertRaises(subprocess.CalledProcessError):
                vpn.connect()
            self.assertEqual(run.call_count, 1)

    def test_disconnect_does_not_touch_other_connections(self):
        with patch.object(vpn, "profile_uuid", return_value="vpn-id"), \
                patch.object(vpn, "connection_state", return_value="connected"), \
                patch.object(vpn, "nmcli") as nmcli:
            vpn.disconnect()
        nmcli.assert_called_once_with("connection", "down", "uuid", "vpn-id")


if __name__ == "__main__":
    unittest.main()
