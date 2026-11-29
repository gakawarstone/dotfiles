# Private Home Manager modules

Put the private module and its inputs in a separate consumer flake. The public
dotfiles flake already exposes `extendModules` for both `gws@arch` and `gklaptop`.
Arch accepts Home Manager modules directly. For `gklaptop`, add imports to
`home-manager.users.gws` through a NixOS module.

## Consumer flake

Create these files outside the dotfiles checkout. Point the `dotfiles` input at
a branch or commit containing `dotfiles.sharedSkills.exclude` if the default
branch predates it.

`flake.nix`

```nix
{
  inputs.dotfiles.url = "github:gakawarstone/dotfiles";
  inputs.extension.url = "path:./example-extension";

  outputs =
    { dotfiles, extension, ... }:
    let
      extraHome = {
        imports = [ extension.homeManagerModules.default ];
        dotfiles.sharedSkills.exclude = [ "wizard" ];
      };
    in
    {
      homeConfigurations."gws@arch" = dotfiles.homeConfigurations."gws@arch".extendModules {
        modules = [ extraHome ];
      };

      nixosConfigurations.gklaptop = dotfiles.nixosConfigurations.gklaptop.extendModules {
        modules = [ { home-manager.users.gws.imports = [ extraHome ]; } ];
      };
    };
}
```

`example-extension/flake.nix`

```nix
{
  outputs =
    { self }:
    {
      homeManagerModules.default =
        { pkgs, ... }:
        {
          home.file.".agents/skills/wizard".source = pkgs.writeTextDir "SKILL.md" ''
            ---
            name: wizard
            description: Example skill for testing the handoff.
            ---
            This is a placeholder for the replacement skill.
          '';
        };
    };
}
```

Replace the `extension` URL in the consumer flake with the flake that exports
your module. Keep its URL and lockfile with the consumer. Configure any access
credentials outside the flake. Use runtime secret management for secret values,
since Nix copies flake sources and generated files into the store.

## Hand off existing skill paths

The example transfers `~/.agents/skills/wizard` in one Home Manager generation.
List only the names the replacement takes over. The public module skips both
the links and its activation checks for those names and still manages the other
active skills. An extension with no overlapping skills can omit `exclude`.

Keep `~/.agents/skills` as a real directory and let each module manage its own
entries. Before switching, follow the [shared skill target inspection](shared-skills.md#before-enabling-a-shared-skill)
for any existing local or Stow-managed paths. A link owned by the previous Home
Manager generation can be replaced by the new generation directly.

## Evaluate without activation

From the consumer directory, lock the inputs and evaluate both derivations.
If the consumer uses Git, stage the example files before locking.

```sh
nix flake lock
nix eval --raw --no-update-lock-file '.#homeConfigurations."gws@arch".activationPackage.drvPath'
nix eval --raw --no-update-lock-file '.#nixosConfigurations.gklaptop.config.system.build.toplevel.drvPath'
```
