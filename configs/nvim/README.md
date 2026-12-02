# nvim

Personal Neovim configuration for Neovim 0.11 and newer.

## Nix

```console
nix run github:gakawarstone/nvim
```

The app and `nix develop` put `nvim-tools` on `PATH` and set `NVIM_NIX=1`.
Mason skips automatic installs and keeps `PATH` as supplied. The app uses
the separate profile `gakawarstone-nvim`.

### Tools for system Neovim

```bash
tools="$(nix build --no-link --print-out-paths github:gakawarstone/nvim#nvim-tools)"
PATH="$tools/bin:$PATH" NVIM_EXTERNAL_TOOLS=1 /usr/bin/nvim
```

`NVIM_EXTERNAL_TOOLS=1` applies the same Mason settings to a system Neovim
and keeps Blink's usual matcher. In either mode, Neovim uses JetBrains
`kotlin-lsp` when it is on `PATH`.

### Select tools in your flake

Set `paths` to the packages you want. Here `nvim` is the flake input.

```nix
let
  base = nvim.packages.${system};
  pkgs = nvim.inputs.nixpkgs.legacyPackages.${system};
  tools = base.nvim-tools.override {
    paths = [ pkgs.lua-language-server pkgs.stylua ];
  };
in {
  packages.${system} = {
    nvim-tools = tools;
    default = base.default.override { inherit tools; };
  };
  devShells.${system}.default = nvim.devShells.${system}.default.override { inherit tools; };
}
```

To remove packages from the default bundle, filter its `paths`. Tools already
on your `PATH` remain available to Neovim.

```nix
tools = base.nvim-tools.override (old: {
  paths = builtins.filter (p: p != pkgs.pyright) old.paths;
});
```
