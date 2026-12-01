# nvim

Personal Neovim configuration for Neovim 0.11 and newer.

## Nix

Run the configuration directly without installing it:

```console
nix run github:gakawarstone/nvim
```

The flake supplies Neovim, its runtime dependencies, and a bundle of language
servers and formatters. The standalone app uses
`NVIM_APPNAME=gakawarstone-nvim` to keep its data separate from an existing
`~/.config/nvim` installation. lazy.nvim manages plugins, and the Nix
toolchain compiles Tree-sitter parsers locally. The app and `nix develop`
set `NVIM_NIX=1`, which skips Mason auto-installation and leaves `PATH`
untouched by Mason.

### Tools for system Neovim

Another flake can use `inputs.nvim.packages.${system}.nvim-tools` to get the
language tools separately. With this configuration installed on Arch, run
the system Neovim with the bundle on `PATH`:

```bash
tools="$(nix build --no-link --print-out-paths github:gakawarstone/nvim#nvim-tools)"
PATH="$tools/bin:$PATH" NVIM_EXTERNAL_TOOLS=1 /usr/bin/nvim
```

`NVIM_EXTERNAL_TOOLS=1` skips Mason auto-installation and its `PATH` changes
while keeping Blink's usual matcher. If neither variable is set to `1`,
Mason prepends its bin directory to `PATH` and uses its registry to install
tools requested by each filetype.

The bundle includes the Kotlin server from nixpkgs. In either external-tools
mode, the configuration prefers JetBrains `kotlin-lsp` when it is on
`PATH`. Supply tools for Angular, C#, Fish, Java, Solidity and V separately
when needed.

### Home Manager

Add the flake to your inputs and import its module:

```nix
{
  inputs.nvim.url = "github:gakawarstone/nvim";

  outputs = { home-manager, nvim, ... }: {
    # Add nvim.homeManagerModules.default to your Home Manager modules.
  };
}
```

Enable the configuration to include the bundle automatically. Use
`extraPackages` to add tools or give them precedence on Neovim's `PATH`:

```nix
{
  programs.gakawarstone-nvim = {
    enable = true;
    extraPackages = [ pkgs.jdt-language-server ];
  };
}
```

The module uses the caller's nixpkgs, including `kotlin-lsp` if an overlay
provides it. The module owns `~/.config/nvim`. Remove any existing Home
Manager declaration for that path before enabling it.
