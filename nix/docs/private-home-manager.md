# Private Home Manager configuration

The dotfiles flake is the entry point on both `gws@arch` and `gklaptop`. Its
`private-home` input defaults to a public no-op provider, so evaluation never
requires private repository access. Nix 2.26 or newer is required for the
relative input. Override it with the gkstack flake to enable its Home Manager
module for gws. The module installs `unslop` by default, with automatic
invocation allowed; its other skills are not installed by this integration.
Other independently installed skills remain discoverable according to their own
invocation policies.

Clone the private repository separately using your normal Git credentials. This
revision is available on its remote master and contains the Home Manager module:

```sh
git clone https://github.com/gakawarstone/gkstack "$HOME/code/sandbox/gkstack"
git -C "$HOME/code/sandbox/gkstack" checkout df48c842a988050d0a52b9249629050f799f82d4
private_home_ref="git+file://$HOME/code/sandbox/gkstack?rev=df48c842a988050d0a52b9249629050f799f82d4"
```

If the checkout already exists, fetch and inspect its state before checking out
that revision. A local Git reference lets root access the source during a NixOS
rebuild without relying on the user's Git credentials. Update the revision after
reviewing newer commits. Pass the override on every build or switch: omitting it
returns to the public provider. `--no-write-lock-file` keeps the private source
out of the public lock file. Nix copies source files into the world-readable Nix
store; do not put secrets in the provider. Keep authentication outside flake URLs.

Evaluate from the dotfiles root without activation:

```sh
nix eval --raw --no-write-lock-file --override-input private-home "$private_home_ref" \
  '.#homeConfigurations."gws@arch".activationPackage.drvPath'
nix eval --raw --no-write-lock-file --override-input private-home "$private_home_ref" \
  '.#nixosConfigurations.gklaptop.config.system.build.toplevel.drvPath'
```

Omit the override and use `--no-update-lock-file` to evaluate the public default.
Before activation inspect `~/.agents/skills/unslop` and preserve any existing
local copy or link outside that path. On the current PC it is a link to the
local gkstack checkout; move the link to a safe backup before switching. The
existing `~/.codex/skills/unslop` link can continue pointing to
`~/.agents/skills/unslop`. Inspect each machine separately. Home Manager stops
before linking if an unmanaged target or a symlinked parent remains, including
on NixOS with automatic backups. See [shared skills](shared-skills.md) for the
full migration checks. If a gkstack skill is also tracked by dotfiles, gkstack
owns that target in the same generation.

After inspection, activate from dotfiles with the same reference:

```sh
nix run .#home-manager -- switch --flake '.#gws@arch' \
  --no-write-lock-file --override-input private-home "$private_home_ref"
make -C nix switch CONFIGURATION=gklaptop PRIVATE_HOME="$private_home_ref"
```

`PRIVATE_HOME` also applies to the laptop `build`, `test`, and
`switch-install-bootloader` targets. A NixOS switch can change system state
before a Home Manager activation error; evaluate and inspect targets first.
