from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "bins/local-qwen-server"
BASH = shutil.which("bash")


class LocalQwenServerTests(unittest.TestCase):
    def run_server(self, state):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def fake(name, body):
                path = root / name
                path.write_text(f"#!{BASH}\n" + body + "\n")
                path.chmod(0o755)

            fake("systemctl", """
echo "$2" >> calls
case "$2" in
    start) : > started ;;
    is-active)
        if [ ! -f started ]; then echo inactive
        elif [ -f retried ]; then echo active; exit 0
        else echo "$STATE"
        fi
        exit 3 ;;
esac
""")
            fake("curl", """echo curl >> calls
[ -f retried ] && echo '{"status":"ok"}'""")
            fake("jq", "read -r response && [ -n \"$response\" ]")
            fake("sleep", "echo sleep >> calls; : > retried")
            fake("journalctl", 'echo "journal $*"')
            result = subprocess.run(
                [BASH, SCRIPT], cwd=root,
                env={"PATH": tmp, "STATE": state},
                capture_output=True, text=True, timeout=5,
            )
            return result, (root / "calls").read_text().splitlines()

    def test_stops_before_health_probe_and_prints_journal(self):
        for state in ("inactive", "failed"):
            with self.subTest(state=state):
                result, calls = self.run_server(state)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(calls, ["is-active", "reset-failed", "start", "is-active"])
                self.assertIn("journal --user --unit local-qwen.service", result.stderr)

    def test_retries_while_activating_until_healthy(self):
        result, calls = self.run_server("activating")
        self.assertEqual(result.returncode, 0)
        self.assertEqual(calls[-4:], ["curl", "sleep", "is-active", "curl"])
        self.assertEqual(result.stderr, "")


class RemoteQwenServerTests(unittest.TestCase):
    def run_server(self, ssh_status, healthy=True):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            script = root / "server"
            script.write_text(
                SCRIPT.with_name("local-qwen-server-remote").read_text().replace("@host@", "pc")
            )
            for name, body in {
                "ssh": f'echo "ssh $*" >> calls; exit {ssh_status}',
                "curl": "echo curl >> calls; " + ("echo ok" if healthy else "exit 7"),
                "jq": 'read -r response && [ -n "$response" ]',
                "sleep": ":",
                "journalctl": 'echo "journal $*"',
            }.items():
                path = root / name
                path.write_text(f"#!{BASH}\n{body}\n")
                path.chmod(0o755)
            result = subprocess.run(
                [BASH, script], cwd=root, env={"PATH": tmp},
                capture_output=True, text=True, timeout=20,
            )
            return result, (root / "calls").read_text().splitlines()

    def test_starts_the_server_on_the_host_and_checks_the_tunnel(self):
        result, calls = self.run_server(0)
        self.assertEqual(result.returncode, 0)
        self.assertTrue(calls[0].endswith(" pc .local/bin/local-qwen-server"))
        self.assertEqual(calls[1:], ["curl"])

    def test_explains_an_unreachable_host_only_for_ssh_errors(self):
        for status, explained in ((255, True), (1, False)):
            with self.subTest(status=status):
                result, calls = self.run_server(status)
                self.assertEqual(result.returncode, 1)
                self.assertEqual(len(calls), 1)
                self.assertEqual("Нет связи с ПК (pc)" in result.stderr, explained)

    def test_prints_the_tunnel_journal_when_it_does_not_open(self):
        result, _ = self.run_server(0, healthy=False)
        self.assertEqual(result.returncode, 1)
        self.assertIn("--unit local-qwen-tunnel.service", result.stderr)


if __name__ == "__main__":
    unittest.main()
