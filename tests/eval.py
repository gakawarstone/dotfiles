"""Score recurring dotfiles failures. See docs/eval.md for evidence and manual cases."""
import argparse
import io
import json
from pathlib import Path
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "configs/quickshell/.config/quickshell/scripts"))


def profiles():
    subprocess.run(["lua", "tests/test_hyprland_profiles.lua"], cwd=ROOT, check=True,
                   stdout=subprocess.DEVNULL, timeout=10)


# One point per outcome, regardless of how many tests exercise it.
CASES = {
    "host-selection": ("test_machine_commands.DetectionTests",),
    "activation": ("test_machine_commands.NixosTests",),
    "profiles": (profiles,),
    "ownership": ("test_files_ownership", "test_mutable_config_ownership"),
    "first-login": ("test_zen_ownership", "test_secret_target_ownership"),
    "interrupted-sync": ("test_sunshine_config_sync",),
    "theme": ("test_toggle_theme",),
    "startup": ("test_hyprland_autostart",),
    "capture": ("test_screen",),
    "lock": ("test_lock",),
    "ps5": ("test_ps5_pro",),
    "codex-usage": ("test_codex_usage",),
    "claude-usage": ("test_claude_usage.CacheTest",),
    "launcher": ("test_auto_update",),
}


def evaluate(checks):
    suite = unittest.TestSuite()
    for check in checks:
        if callable(check):
            suite.addTest(unittest.FunctionTestCase(check))
        else:
            tests = unittest.defaultTestLoader.loadTestsFromName(check)
            if not tests.countTestCases():
                print(f"No tests found for {check}", file=sys.stderr)
                return False
            suite.addTests(tests)
    log = io.StringIO()
    result = unittest.TextTestRunner(stream=log, verbosity=2).run(suite)
    passed = (result.testsRun > 0 and result.wasSuccessful()
              and not result.skipped and not result.expectedFailures)
    if not passed:
        print(log.getvalue(), file=sys.stderr)
    return passed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="write scores as JSON")
    parser.add_argument("cases", nargs="*", help=", ".join(CASES))
    args = parser.parse_args()
    selected = args.cases or list(CASES)
    for name in selected:
        if name not in CASES:
            parser.error(f"unknown case {name!r}")
    scores = {}
    for name in dict.fromkeys(selected):
        scores[name] = evaluate(CASES[name])
        if not args.json:
            print("PASS" if scores[name] else "FAIL", name, flush=True)
    passed = sum(scores.values())
    if args.json:
        print(json.dumps({"passed": passed, "total": len(scores), "cases": scores}, indent=2))
    else:
        print(f"{passed}/{len(scores)} cases passed")
    return int(passed != len(scores))


if __name__ == "__main__":
    sys.exit(main())
