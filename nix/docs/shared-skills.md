# Shared agent skills

Home Manager installs the same skills on `gws@arch` and `gklaptop`. Edit
`programs.gkstack.skills` in [shared-skills.nix](../home/gws/shared-skills.nix)
to select skills from [gkstack](https://github.com/gakawarstone/gkstack).
Codex and OpenCode read `~/.agents/skills`. Claude Code reads only
`~/.claude/skills`, so [claude.nix](../home/gws/apps/claude.nix) links every shared
skill there too.

Codex and Claude Code can select `one-by-one` and `unslop` automatically. Invoke
`blast-radius`, `grill-with-docs`, `grilling`, `to-tasks`, `typst` and `wizard`
by name. Codex takes this from each skill's `agents/openai.yaml`, and Claude Code from
`skillOverrides` in
[shared-settings.json](../../configs/claude/shared-settings.json).

Run `nix flake update gkstack` from the dotfiles root to update the pinned source.

Home Manager also installs local directories under
`configs/agents/.agents/skills/`. It ignores `skills-disabled/`, including
the old local copy of `wizard`. Use only one source per skill. To enable a
local copy, remove its name from the gkstack list and stage the move into
`skills/` before rebuilding.

`blast-radius` is a standalone local review skill. It checks consequences
beyond the diff without editing the implementation. Its `SKILL.md` sets
`disable-model-invocation: true` so [OpenCode v2](https://opencode.ai/docs/skills/#frontmatter)
keeps it out of the model's default skill list while allowing explicit use by ID.

`grill-with-docs` is a local skill adapted from
[mattpocock/skills](https://github.com/mattpocock/skills) at `688f28b`. It reads the
installed `grilling` skill as a file, because Claude Code cannot call a skill that
only the user may invoke. Keep `grilling` enabled with it. Upstream's
`domain-modeling` skill is bundled as a reference file, so it is not listed as a
separate skill.

If `~/.agents/skills/unslop` still points to a local checkout, move that link
to a backup outside the skills directory before the first switch. Remove a
`~/.codex/skills/unslop` link pointing to `~/.agents/skills/unslop`, because Codex
can list both copies. Home Manager updates its own existing `wizard`
link on activation.

Active skills use Nix store snapshots. Checkout edits require a rebuild and
activation before agents see them; generations retain their own snapshots.
Git-backed flakes include only files known to Git. This choice applies to shared
skills, not other dotfiles. Herdr keeps its editable out-of-store link.

## Before enabling a shared skill

1. Inspect `~/.agents`, `~/.agents/skills`, and the target skill, including
   symlinks and their destinations. Compare any existing skill with the tracked
   version; preserve local changes elsewhere before moving anything. Never delete
   a local skill merely to make activation succeed.
2. The repository no longer ships a Stow-based installer. An old checkout may
   still contain a retired local `gkdots/config.py`; leave it unused and skip
   any Stow-based installation for `agents` or the skill before handing the
   path to Home Manager. Do not run Stow's `-D` on the package after Home
   Manager takes ownership: it could remove or interfere with links.
3. Stow may have made `~/.agents` or `~/.agents/skills` a single symlink into a
   checkout. Unfold it manually into real directories while preserving every
   unrelated entry and destination. Move each conflicting target to a safe backup
   after inspecting it. When at least one shared skill is active, Home Manager
   requires the parent directories to be real and stops before changing Home
   Manager files if a named target exists outside a Home Manager generation,
   including when NixOS has its automatic backup policy enabled. Links from an
   existing Home Manager generation are allowed, so inspect those too.

The same rule covers `~/.claude/skills`. Home Manager leaves the rest of that
directory alone, including `synced`, which Claude Code manages.

The checks do not make a later Stow invocation safe. Keep one installer responsible
for each active target. The existing Stow workflow remains available for other
packages. With no active shared skills, the target check is skipped.

## Evaluate and build without activation

From the repository root:

```sh
nix flake check --no-build --no-update-lock-file
nix build --no-link --no-update-lock-file '.#homeConfigurations."gws@arch".activationPackage'
nix eval --raw --no-update-lock-file '.#nixosConfigurations.gklaptop.config.system.build.toplevel.drvPath'
bash tests/shared-skill-targets.sh
```

Git-backed flakes include tracked files only. During migration, if new modules
are still untracked, use `path:.` instead of `.` in these flake references. The
bat configuration is a Nix store snapshot of `configs/bat/.config/bat/config`;
edits to that file take effect after applying a new Home Manager generation.

`gws@arch` is intentionally minimal: it manages active shared skills, the bat,
lazygit, zathura, OpenCode, Starship, Yazi, fish, GTK 4, Herdr, Hyprland, Foot, Quickshell, Zen and Sunshine configurations, Okular color schemes, PS5 and XDG links, and selected screen, lock, webcam, theme, stay and tgsend scripts,
IdeaVim, and the IDEA plugins described in
[idea-plugins.md](idea-plugins.md). It uses
`/home/gws` and Home Manager state version `26.05`. It does not install the
laptop's apps, secrets, or complete desktop profile. Before adopting it, inspect any
existing standalone Home Manager configuration and generation on the PC. If one
already exists, merge the shared module into that configuration and retain its
existing state version instead of replacing it with this minimal configuration;
switching to a minimal generation can remove other Home Manager-managed links.

After the checks and the manual migration above, the standalone command from the
repository root is:

```sh
nix run .#home-manager -- switch --flake '.#gws@arch'
```

That command activates changes. On the laptop, the shared module is included in
the existing `gklaptop` NixOS rebuild; follow the same target inspection before
activating it. A failed Home Manager check during a NixOS switch does not undo
other parts of that switch. Evaluation and building alone do not inspect or alter
either home.
