# Programming languages

[languages.nix](../home/gws/languages.nix) installs the same toolchains on the PC
and the laptop.

| Language | Version | Notes |
| --- | --- | --- |
| Node.js | 26 | `npm install --global` writes to `~/.npm-global` |
| Python | 3.14, 3.13 | 3.13 only as `python3.13`, for projects without support for 3.14 |
| Go | 1.27 | |
| .NET SDK | 11 | Cannot build .NET Framework projects |
| Bun | Latest from `nixpkgs-unstable` | |
| Java | 25, also 24 and 21 in `~/.jdks` | See [Java SDKs](../README.md#java-sdks) |
| Rust | Latest stable from `nixpkgs-unstable` | With Cargo, Clippy, rustfmt and a matching rust-analyzer in Neovim |

Updating `flake.lock` brings new minor versions. Change a major version in the
module.

## Python

Prebuilt wheels such as NumPy and Pillow expect libstdc++ and zlib from the system,
which a Python from Nix does not find.
[python-for-wheels](../packages/python-for-wheels.nix) therefore loads both
libraries itself. Wheels that need more, for example OpenGL, may still fail. On Arch,
use a Python from uv for them: `uv venv --managed-python`.

On Arch, `python` and `python3` stay the system Python. HPLIP, GNOME Music and other
packages start `python3` from `PATH` and need modules from pacman. Use `python3.14`
or uv for projects, and do not remove the `python` package.

## Rust

The toolchain is fixed instead of using rustup, because no project here needs nightly
or a `rust-toolchain` file. For an exception, run rustup from Nix, which keeps its
toolchains in `~/.rustup`:

```sh
nix shell nixpkgs#rustup --command cargo +nightly build
```

## Environment

[config.fish](../../configs/fish/.config/fish/config.fish) sets `DOTNET_ROOT`, which
compiled .NET programs need to find the runtime, and `NPM_CONFIG_PREFIX`. Desktop
programs see them after the next login. On Arch, `JAVA_HOME` is not set, and tools
use `java` from `PATH`.

## Moving Arch from pacman

After `make switch`, log in again and check that `type -a node go cargo java` lists
`~/.nix-profile/bin` first. Then check each old package with `pactree -r <package>`
before removing it. `nodejs`, `npm` and `jdk21-openjdk` stay while packages such as
`zed` and `intellij-idea-oss` depend on them. Building AUR packages can
install `go` or `rust` again as build dependencies.
