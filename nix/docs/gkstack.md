# gkstack skills

The dotfiles flake pins the public gkstack repository and enables its Home
Manager module for `gws@arch` and `gklaptop`. The module installs `unslop` by
default with automatic invocation allowed. Its other skills are not installed
by this integration. Independently installed skills remain discoverable under
their own invocation policies. If a skill is also tracked by dotfiles, gkstack
owns that target in the same generation.

Before activation inspect `~/.agents/skills/unslop` and preserve any existing
local copy or link outside that path. On the PC it is a link to the local
checkout; move the link to a safe backup before switching. The existing
`~/.codex/skills/unslop` link can continue pointing to `~/.agents/skills/unslop`.
Inspect each machine separately. Home Manager stops before linking if an
unmanaged target or a symlinked parent remains, including on NixOS with
automatic backups. See [shared skills](shared-skills.md) for migration checks.
A NixOS switch can change system state before a Home Manager activation error.

From the dotfiles root, evaluate without activation:

```sh
nix eval --raw --no-update-lock-file '.#homeConfigurations."gws@arch".activationPackage.drvPath'
nix eval --raw --no-update-lock-file '.#nixosConfigurations.gklaptop.config.system.build.toplevel.drvPath'
```

After inspecting targets, activate with `nix run .#home-manager -- switch --flake
'.#gws@arch'` on Arch or `make -C nix switch CONFIGURATION=gklaptop` on NixOS.
Update the pin from dotfiles with `nix flake update gkstack`.
