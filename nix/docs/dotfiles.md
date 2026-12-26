# Laptop dotfiles

The laptop uses an editable checkout at `~/dotfiles` for Herdr and the
Quickshell **Setup** shortcuts. A Nix rebuild does not fetch or update it.
Hyprland, Quickshell and Foot use configurations
from the active Home Manager generation. Edit their sources in the repository
and apply a new generation to use the changes. Start a fresh graphical session
so running applications load the new files.

`nix/home/gws/editor.nix` patches the pinned Neovim source to select the official
JetBrains Kotlin server installed by Nix and give ktlint a 10-second formatting
timeout for JVM startup. Other filetypes keep the 500 ms save timeout. Running
`make -C nix switch` from the repository root includes these changes without
overriding the input to a local checkout.
Remove `nix/home/gws/nvim-kotlin.patch` and the source override when the `nvim` input
is updated to a revision that includes these changes. Completion remains manual:
press `Ctrl-Space` in insert mode to show suggestions.

The Kotlin server runs on Java 25, while its Gradle importer defaults to a
Nix-provided Java 21 so it works with Gradle 8 projects and avoids incompatible
downloaded JDKs. An explicit `com.jetbrains.ls.imports.gradle.java.home` in
`IJ_JAVA_OPTIONS` can override the default for other projects.

For user `gws`, clone this repository before starting the desktop:

```sh
git clone git@github.com:gakawarstone/dotfiles.git ~/dotfiles
```

If SSH authentication has not been restored yet, use the HTTPS URL instead:

```sh
git clone https://github.com/gakawarstone/dotfiles.git ~/dotfiles
```

Home Manager links only Herdr's `config.toml` to the checkout. The application
keeps its runtime files in the local Herdr configuration directory and its
endpoint catalog under `$XDG_STATE_HOME/herdr/client`. Stop Herdr before the
first activation that replaces its old Home Manager directory link. The
migration copies existing session files into the new local directory and
leaves the originals in the checkout.

Before the first activation, preserve any existing local configurations or Stow
links at `~/.config/hypr` and `~/.config/quickshell` so Home Manager can manage
those paths. Build the intended laptop configuration before activating.
Hyprland starts Quickshell and Hyprpaper when the laptop session opens. Launch
the browser and other apps manually. `nix/home/gws/desktop/laptop-commands.nix` installs the
shell wrappers with their runtime dependencies. `screen`, `toggle_theme` and its
Okular helper use repository snapshots, so changes require a rebuild. The
Mocha/Latte selection lives in `$XDG_STATE_HOME/dotfiles-theme/current`
(`~/.local/state/dotfiles-theme/current` by default). `toggle_theme` changes the
selection immediately. Hyprland, Hyprpaper, Quickshell, GTK and Foot share that selector.
Each laptop generation provides its own palettes and wallpapers. Arch links
those files to the editable checkout. The old GTK state is left untouched for
rollback. First activation takes the selection from the old Hyprland
theme link in `~/dotfiles`, with Mocha as the default.

Other desktop configuration in this repository must be installed using the
root README's setup instructions. Home Manager also supports the shared agent skills described in
the [shared skills guide](shared-skills.md). The Nix configuration manages the
links and wrappers listed above. The VM does not depend on this checkout.

## Laptop trial and rollback

Use a local console. Build the candidate first and record its Git revision,
`readlink -f /run/booted-system`, and
`readlink -f /nix/var/nix/profiles/system` so you can identify the working boot
entries. Keep the existing `~/dotfiles` checkout available for older generations
that still link to it. Build the candidate in a separate checkout if you need to
preserve local edits for rollback.

Before `make -C nix test CONFIGURATION=gklaptop`, save each occupied path that
the trial needs to take over. Run as the desktop user from the repository root.
The example lists the seven paths moved during the November trial. Include only
occupied paths that need to move, and record the suffix and list for recovery.

```sh
suffix=".pre-dotfiles-$(date +%Y%m%dT%H%M%S)"
printf 'Trial backup suffix: %s\n' "$suffix"
bash scripts/trial-home-paths.sh save "$suffix" \
  .config/hypr .config/quickshell .config/foot/foot.ini .config/foot/theme.ini \
  .codex/AGENTS.md .config/fish/config.fish .config/lazygit/config.yml
```

Once `save` succeeds and you have recorded the suffix, run
`make -C nix test CONFIGURATION=gklaptop`.

`test` changes the running system and keeps the boot default. To roll back,
boot the previously working entry, using the boot menu if needed. Compare
`readlink -f /run/booted-system` with the recorded path or the older entry you
selected. Wait for `home-manager-gws.service` to finish before restoring home
paths. Home Manager can remove trial links when the booted generation does not
provide them. It leaves the saved originals alongside those paths.
Between generations that both manage the new desktop configs, rollback restores
their files automatically. Restoring a legacy Stow link still requires the
original files at its target.

Set `suffix` to the recorded value in the new console and run `restore` with
the same paths. For the November trial, the recorded suffix was
`.pre-dotfiles-gklaptop-activate.FVmO3qnp`.

```sh
bash scripts/trial-home-paths.sh restore "$suffix" \
  .config/hypr .config/quickshell .config/foot/foot.ini .config/foot/theme.ini \
  .codex/AGENTS.md .config/fish/config.fish .config/lazygit/config.yml
```

The script keeps all backups. It copies missing paths back, including the exact
targets of saved symlinks, and reports any occupied path for inspection. Compare
each occupied path with its backup and keep the one appropriate to the booted
generation. If the trial left a generated file or a dangling link, inspect it
and move it aside individually before retrying. Run `restore` a second time to
check that it leaves the recovered paths in place. Verify the config contents
and symlink targets, then start a fresh graphical session.

The minimal NixOS VM test exercises the normal reboot and a one-time selection
of an older entry. Run it from the repository root on a machine with KVM.

```sh
nix build --no-link --impure --file tests/gklaptop-trial-rollback.nix
```

## Agent settings

Codex, Claude Code and OpenCode share their instructions and skills on both hosts.
Changes take effect after applying a new Home Manager generation.

| Live path | Source | Method |
| --- | --- | --- |
| `~/.codex/AGENTS.md`, `~/.claude/CLAUDE.md`, `~/.config/opencode/AGENTS.md` | `configs/agents/AGENTS.md` | Read-only link |
| `~/.agents/skills/*`, `~/.claude/skills/*` | See [shared skills](shared-skills.md) | Read-only link |
| `~/.codex/rules/shared.rules` | `configs/codex/.codex/rules/shared.rules` | Read-only link |
| `~/.codex/config.toml` | `configs/codex/shared-config.toml` | Merged on activation |
| `~/.claude/settings.json` | `configs/claude/shared-settings.json` | Merged on activation |
| `~/.pi/agent/extensions/firecrawl.ts` | `configs/pi/firecrawl.ts` | Read-only link |
| `~/.pi/agent/settings.json` (PC) | `configs/pi/shared-settings.json` | Merged on activation |
| `~/.pi/agent/themes/catppuccin-mocha.json` (PC) | `configs/pi/themes/catppuccin-mocha.json` | Read-only link |

Codex, Claude Code and Pi write to their own settings files, and a link into the Nix
store makes those writes fail. Home Manager instead sets the declared keys and
leaves every other key alone. A declared key changed in the agent, such as the
Codex model, returns to the repository value on the next activation. Change it
in the repository to keep it. Removing a key from the repository leaves its last
value in the live file. If a live file is a symlink or cannot be parsed,
activation prints a warning and leaves it unchanged.

Codex saves commands approved with "always allow" to `~/.codex/rules/default.rules`.
That file stays local. Move a rule to `shared.rules` to use it on both hosts.

Credentials, sessions, history, trusted projects and hook approvals stay local.
Never add them to this public repository.

Some parts are installed by their own tools:

- Herdr installs and updates its session hooks. Run
  `herdr integration install claude` and `herdr integration install codex` on a
  new machine, and again when `herdr integration status` reports them as outdated.
  Codex asks to review a new hook before running it.
- Run `codex plugin marketplace upgrade` once on a new machine to download the
  WakaTime plugin. `codex plugin list` fails until then. The `openai-*` plugins
  came with the ChatGPT desktop app, which is no longer installed. Machines that
  had it use their cached copies. A new machine does not get them.
- `openspec init` generates the `opsx-*` prompts in `~/.codex/prompts`.

Pi reads web pages with `fcb` from
[firecrawl-blood](https://github.com/kllymx/firecrawl-blood) through the
`firecrawl_scrape`, `firecrawl_map` and `firecrawl_crawl` tools. `fcb` cannot
search the web, so Pi needs a known URL to start from. The Nix package turns off
the upstream retry through Firecrawl Cloud. Set `FIRECRAWL_CLOUD=on` to allow it.
The rest of `~/.pi` stays local. `pi install` adds to the `packages` list in the
settings, which the next activation resets, so add packages in the repository.

Before the first activation on each machine:

1. Check whether `~/.codex`, `~/.claude`, `~/.claude/skills`, `~/.config/opencode`
   or `~/.pi/agent/extensions` is a symlink. If so, unfold it into a real directory
   while preserving its contents and other links.
2. Inspect the linked paths from the table. Move an existing file or link that
   does not come from Home Manager to a backup. The pre-activation check refuses
   occupied targets, except for the OpenCode file on the laptop, where Home
   Manager makes its usual backup.
3. Keep Stow away from these paths. The repository no longer ships a Stow-based
   installer. An old checkout may keep a retired local `gkdots/config.py`; leave
   it unused.
4. Apply the Home Manager configuration, then verify the links and check that the
   local keys in `config.toml` and `settings.json` are intact. Inspect the laptop
   separately; its existing files have not been checked here.

## Default applications on Arch and the laptop

Home Manager generates `~/.config/mimeapps.list` from
`nix/home/gws/desktop/default-apps.nix`. Each profile selects
`dotfiles.defaultApps.profile`. Edit the shared mappings or the corresponding
profile defaults there. Yazi keeps its own opening rules.

| Type | Arch | NixOS laptop |
| --- | --- | --- |
| Web | Zen, Vivaldi for about and unknown | Helium |
| Mail links and `.eml` files | MailCraft | MailCraft |
| Message links (`mid:`) | Thunderbird | Thunderbird |
| Plain text | Existing Neovim launcher | Neovim in Foot |
| PDF | Okular | Zathura |
| JPEG and PNG | PhotoCraft | feh |
| MP4 and Matroska | mpv | mpv |
| WebM | Firefox | mpv |

The old Arch file had no explicit video or image entries. The mappings capture
the installed XDG choices, including PhotoCraft for images. The laptop
previously specified only the browser. Its other defaults follow the installed
apps and Yazi's first PDF and image rules. Arch-specific schemes and PortProton
stay on Arch. Each Windows MIME type now has its own entry.

Home Manager installs hidden `dotfiles-telegram.desktop` and
`dotfiles-thunderbird.desktop` entries in the profile. Both machines use the Nix
Telegram and the `thunderbird` command on PATH, which is policy-enabled on the
laptop.
Existing launchers with generated names can stay in place.

Before migrating, inspect both paths with
`ls -l ~/.config/mimeapps.list ~/.local/share/applications/mimeapps.list`.
An existing Home Manager link can be replaced directly. On Arch, back up
unmanaged config files and release any Stow links or linked parent directories
first. The ownership check rejects these even when their contents match.
Arch leaves the legacy data file alone. The laptop continues to manage both
paths with the usual Home Manager backup policy.

Check the generated files and evaluate both configurations without activation:

```sh
nix build --no-link .#checks.x86_64-linux.{desktop-config,home-evaluation,host-evaluation}
```
