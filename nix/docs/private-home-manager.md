# Private Home Manager configuration

Run all build and switch commands from the dotfiles checkout. The root flake
imports `private-home.homeManagerModules.default` for `gws@arch` and the `gws`
user on `gklaptop`. In a public checkout, this input points to the empty module
in [`nix/home/private/`](../home/private/flake.nix). Nix 2.26 or newer supports
this repository-relative input.

## Provide a private module

Pass the flake reference of a module provider as `--override-input private-home`.
It can point to a local checkout or a private Git flake. Pin a commit in a Git
reference to repeat a build later. Nix keeps this override out of the public
`flake.lock`. Keep access credentials outside Nix source files and use runtime
secret management for secret values. Nix copies flake sources into the store.

To try the setup, save this as `flake.nix` in a directory outside dotfiles.

```nix
{
  outputs =
    { self }:
    {
      homeManagerModules.default =
        { pkgs, ... }:
        {
          dotfiles.sharedSkills.exclude = [ "wizard" ];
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

## Hand off existing skill paths

The example transfers `~/.agents/skills/wizard` in one Home Manager generation.
List only the names the replacement takes over. The public module skips both
the links and its activation checks for those names and still manages the other
active skills. If the private provider already exports a reusable module, its
`homeManagerModules.default` can import that module and set `exclude` alongside
it. When the sets of paths are disjoint, omit `exclude`.

Keep `~/.agents/skills` as a real directory and let each module manage its own
entries. Before switching, follow the [shared skill target inspection](shared-skills.md#before-enabling-a-shared-skill)
for any existing local or Stow-managed paths. A link owned by the previous Home
Manager generation can be replaced by the new generation directly.

## Evaluate without activation

From the dotfiles repository root, evaluate both configurations with the
example provider. Omit the override to evaluate with the empty module.

```sh
private_home_ref=path:/absolute/path/to/example-private-home
nix eval --raw --override-input private-home "$private_home_ref" \
  '.#homeConfigurations."gws@arch".activationPackage.drvPath'
nix eval --raw --override-input private-home "$private_home_ref" \
  '.#nixosConfigurations.gklaptop.config.system.build.toplevel.drvPath'
```

## Apply the configuration

After checking the managed paths, use the same dotfiles checkout with the
reference to your private provider. Choose the command for the machine in use.

```sh
nix run .#home-manager -- switch --flake '.#gws@arch' \
  --override-input private-home "$private_home_ref"
make -C nix switch CONFIGURATION=gklaptop PRIVATE_HOME="$private_home_ref"
```

The laptop Makefile also accepts `PRIVATE_HOME` for `build` and `test`. Its
switch commands run `nixos-rebuild` as root. If the source uses SSH credentials
available to your user, pass a reference to a local checkout of the provider.
