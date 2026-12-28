# Neovim

Configuration for Neovim 0.12, used on both machines. [editor.nix](../../nix/home/gws/editor.nix)
installs Neovim, the language servers and the formatters. It sets `NVIM_NIX=1`,
so Mason installs nothing.

| | PC (Arch) | Laptop (NixOS) |
| --- | --- | --- |
| Configuration | `~/.config/nvim-nix-trial`, a link to `~/dotfiles/configs/nvim` | `~/.config/nvim`, a read-only copy in the Nix store |
| Edits apply | After restarting Neovim | After applying a new generation |
| Plugins | `~/.local/share/nvim-nix-trial` | `~/.local/share/nvim` |
| History | `~/.local/state/nvim-nix-trial` | `~/.local/state/nvim` |

The PC keeps the app name `nvim-nix-trial` because its plugins and history are
stored under it.

## Plugins

Both machines use the versions in `lazy-lock.json`. Update them on the PC:

1. Run `:Lazy update`. It changes `lazy-lock.json` in `~/dotfiles`.
2. Restart Neovim, check that it works and commit the file.
3. On the laptop, pull, apply the new generation and run `:Lazy restore`.

Run `:Lazy restore` on the PC as well after pulling a changed `lazy-lock.json`.

On the laptop, Neovim copies the lockfile to `~/.local/state/nvim/lazy-lock.json`
at every start, because lazy.nvim has to write to it. `:Lazy update` works there,
but the next start brings back the versions from the repository in that copy, and
`:Lazy restore` returns the plugins to them.

## First activation on the PC

`~/dotfiles` must already contain `configs/nvim`. An earlier generation left a
directory with a generated lockfile where the link belongs. Move it away first:

```sh
mv ~/.config/nvim-nix-trial ~/.config/nvim-nix-trial.bak
```

## Origin

These files came from [gakawarstone/nvim](https://github.com/gakawarstone/nvim)
at `3b4ee19`, with their commits. The import moved every commit to `configs/nvim`,
so the hashes differ from that repository. `git log -- configs/nvim` shows them.
