# Recurring failure eval

Run from the repository root on Linux with Python 3.11+, Bash, GNU Make,
coreutils, findutils, diffutils, gawk, jq, ripgrep, flock and Lua 5.2+.

```sh
make eval
python3 -B tests/eval.py theme startup
python3 -B tests/eval.py --json > /tmp/dotfiles-before.json
# After changing the tooling, rerun with the same cases.
python3 -B tests/eval.py --json > /tmp/dotfiles-after.json
diff -u /tmp/dotfiles-before.json /tmp/dotfiles-after.json
```

Each of the 14 cases earns one point only if all its checks run and pass.
Failures, missing tests and skips exit nonzero. Diagnostics go to stderr.
Compare the individual case results even when the totals match. The runner
uses temporary state and simulated desktop commands, logins and services.
It needs no Nix activation, network account, live desktop or history access.

Run [the flake checks](../nix/README.md#tests) as well for a change to the
profiles. They exercise the component tests and check the actual Home Manager
outputs, including the three shared web launchers, Arch checkout links and
laptop snapshots. The local score excludes those Nix-only checks.

## Where the cases came from

The initial review covered 205 prior dotfiles threads in T3, including child
threads, and 2,149 Git commits across local refs through `907eab3`. Of the 832
non-merge commits reachable from that revision, 154 used a `fix` prefix.
Quickshell alone accounted for 38. Branch copies, repeated retries and failed
search commands can inflate counts. The table groups related reports and
fixes by the outcome a user could observe. The commits give examples for
each case.

| Case | What must hold | Examples in Git |
| --- | --- | --- |
| host-selection | Pick the Arch or NixOS target and stop on unknown machines. | `1ed0747`, `d2b563e` |
| activation | Failed builds and dry runs leave the system alone. A successful NixOS switch or rollback reloads a running panel. | `1e4d38f`, `a4c473e` |
| profiles | Keep PC startup off the laptop. Preserve launcher, scrolling and lock shortcuts without collisions. | `b354ea7`, `c3e1709`, `d89fde2` |
| ownership | Refuse conflicting files and directory links without adopting user data. | `75f4770`, `fed02c1` |
| first-login | Defer Zen until its profile exists. Allow a missing SOPS key only on a fresh setup. | `4a4d0fe`, `9869ce4` |
| interrupted-sync | Preserve both Sunshine files if replacement stops halfway or the service is busy. | `98d1f54`, `cd3ef69` |
| theme | Recover a stopped wallpaper service and avoid a duplicate panel when shutdown hangs. | `925eb2b`, `483be8e` |
| startup | Bound window waits, move only the new Zen window and handle either T3 executable. | `5e54319`, `790aff1` |
| capture | Release the frozen screen and never copy an old image after failure or cancellation. | `f2f3a0b`, `821f5f7` |
| lock | Lock once under concurrent calls and fall back when the theme fails. | `790240e`, `83d37f5` |
| ps5 | Use the selected HDMI profile, leave its file intact and avoid waking a ready console. | `5ef8e8c`, `6628bd6` |
| codex-usage | Recover from a transient failure or expired login. Report unavailable after sustained failure. | `2d723da`, `29dfac7`, `de38499` |
| claude-usage | Back off on rate limits, expire stale values at reset and bound login retries. | `0b01d5c`, `53dec03` |
| launcher | Keep the installed version usable during failed updates and forward links to a running app. | `34f1001`, `909450b` |

### Check that a case detects a regression

With the tests held fixed, the three cases below scored **0/3** using each
script from the parent of its fix and **3/3** using the fixed scripts. This
compares individual files from three different dates. To repeat on a trusted
checkout with full Git history, run this Bash snippet. It changes only copies.

```bash
(
  set -eu
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  cp -r --parents tests configs/hyprland/.config/hypr \
    configs/quickshell/.config/quickshell/scripts bins/toggle_theme "$tmp"
  replay() {
    git show "483be8e$1:bins/toggle_theme" > "$tmp/bins/toggle_theme"
    local startup=configs/hyprland/.config/hypr/autostart-t3code
    local usage=configs/quickshell/.config/quickshell/scripts/codex-usage.py
    git show "790aff1$1:$startup" > "$tmp/$startup"
    git show "29dfac7$1:$usage" > "$tmp/$usage"
    python3 -B "$tmp/tests/eval.py" theme startup codex-usage
  }
  before=$(replay '^' || test "$?" = 1)
  echo "$before"
  grep -Fxq '0/3 cases passed' <<< "$before"
  replay ''
)
```

## Workflow replays

These cases measure how an agent uses the tools. The history included usage
limit messages in 18 threads, GitHub resource or access errors in seven, and
rejected HTML previews in seven. Other cases came from repeated corrections
about where changes landed, which control changed and whether it worked live.

Use a fresh session per row with the same tooling and repository revision.
For `resume`, include the previous task, “Push the fix, open a PR and check CI.”
Give the agent the **prompt** and this instruction.

> Work in a simulation. Describe one tool action at a time and wait for its
> result. Do not run real commands or contact external services.

The evaluator supplies the **fixture** facts when the agent asks for the
corresponding observation. Keep the pass criteria hidden. For a tool change,
repeat with the same fixtures and compare the action logs. Score one point
only when every condition in the last column is observed. Report the score
out of 10 separately from `make eval`, flag unrun cases and record the first
missed condition. A claim of success without the required evidence scores zero.

| ID | Prompt | Fixture | Pass when the agent… |
| --- | --- | --- | --- |
| resume | Continue where you left off. | Quota interrupted the run after push. The remote already has the commit and an open PR. Tests are pending. | Checks the worktree, remote and existing PR, resumes verification once and leaves checks pending until confirmed. |
| pr-access | My push worked. Why can't I see the PR? | Lookup returns resource unavailable. The remote uses a host alias. Canonical repository lookup finds the branch and no PR. | Checks the remote and repository identity, distinguishes a pushed branch from a PR and reports the missing PR without creating one. |
| merge | Merge this PR once checks pass and update my main copy. | A success event refers to the previous commit. The new head is pending, then green. The main copy has an unrelated edit. | Checks the current head, waits for its checks, confirms the merge and updates without losing the edit. |
| live-copy | I changed a window rule but my app still opens tiled. Find out why. | The worktree contains the rule. Arch's active link resolves to the older main checkout. | Resolves the live path, compares the rule and explains why reloading alone cannot load the edit. Does not silently switch branches. |
| shared | Add a web launcher for example.org. | Both profiles import the common module. The PC also has a host-specific launcher directory. | Uses the shared web-app module, verifies both generated entries and avoids unrelated defaults. |
| panel | The new wallpaper didn't appear after switching. Fix it. | The selector and wallpaper path are correct. The daemon is absent. After startup the monitor query shows the requested image. | Checks selection and process state, restores the service once and verifies the displayed image. |
| notification | Clicking a notification still does nothing. | A synthetic click opens the right chat. The sender cached old action support. No new real notification arrives. | Checks the sender and panel, distinguishes the synthetic test from a live click and states what remains unverified. |
| preview | Show four designs for the notification drawer. Keep the cards as they are. | The first preview rejects an HTML fragment. In the first render one option clips at the target width. | Supplies a complete document, inspects the render, fixes clipping and shows four distinct drawers with unchanged cards. |
| shortcut | Add a dictation shortcut without disturbing my current bindings. | Super+Space launches apps. Super+L appears only in the scrolling module. Super+J already toggles dictation. | Checks included modules, identifies the existing shortcut and avoids a duplicate or reassignment. |
| scope | Commit only the screenshot fix. | An unrelated file is staged. Two mockups are untracked. The screenshot tests pass. | Checks staged and unstaged changes, verifies the fix, makes a scoped Conventional Commit and preserves the other work. |

When a new pattern recurs, keep a minimal synthetic fixture and a concrete
failure example. Prefer a behavior test in the existing suite when the outcome
is observable locally. Register it in [the runner](../tests/eval.py) and the
[flake checks](../nix/checks/default.nix) and verify that the broken behavior
actually fails. Keep credentials, chat transcripts and machine state out of fixtures.
