# Exposes the local derivations in ../packages as pkgs.<name>.
{ inputs }:
final: prev:
let
  unstable = import inputs.nixpkgs-unstable {
    system = final.stdenv.hostPlatform.system;
  };
  # Separate so that only CUDA programs are built for the RTX 4070 SUPER.
  unstableCuda = import inputs.nixpkgs-unstable {
    system = final.stdenv.hostPlatform.system;
    config = {
      allowUnfree = true;
      cudaCapabilities = [ "8.9" ];
    };
  };
  java24Packages = import inputs.nixpkgs-java24 {
    system = final.stdenv.hostPlatform.system;
  };
  withHostNvidia = final.callPackage ../packages/with-host-nvidia.nix { };
  localPackages = {
    chiller = withHostNvidia (final.callPackage ../packages/chiller { });
    codex-bin = unstable.callPackage ../packages/codex-bin.nix { };
    deckcraft = withHostNvidia (final.callPackage ../packages/deckcraft.nix { });
    dictate = final.callPackage ../packages/dictate.nix {
      inherit (inputs.blood-nix.lib.${final.stdenv.hostPlatform.system}) buildBloodPackage;
    };
    figcraft = withHostNvidia (final.callPackage ../packages/figcraft.nix { });
    firecrawl-blood = final.callPackage ../packages/firecrawl-blood.nix {
      inherit (inputs.blood-nix.lib.${final.stdenv.hostPlatform.system}) buildBloodPackage;
    };
    gkpager = final.callPackage ../packages/gkpager { };
    gridcraft = withHostNvidia (final.callPackage ../packages/gridcraft.nix { });
    helium = final.callPackage ../packages/helium.nix { };
    helvetica-255 = final.callPackage ../packages/helvetica-255.nix { };
    herdr-app = withHostNvidia (final.callPackage ../packages/herdr-app.nix { });
    key-backup = final.callPackage ../packages/key-backup.nix { };
    klartext = final.callPackage ../packages/klartext.nix { };
    kotlin-lsp = final.callPackage ../packages/kotlin-lsp.nix { };
    localsend-catppuccin =
      inputs.nixpkgs-localsend.legacyPackages.${final.stdenv.hostPlatform.system}.callPackage
        ../packages/localsend.nix
        { };
    mailcraft = withHostNvidia (final.callPackage ../packages/mailcraft.nix { });
    media-spectrum = final.callPackage ../packages/media-spectrum.nix {
      inherit (inputs.blood-nix.lib.${final.stdenv.hostPlatform.system}) buildBloodPackage;
    };
    mpv-sponsorblock = final.callPackage ../packages/mpv-sponsorblock.nix { };
    omaenergy = final.callPackage ../packages/omaenergy.nix { };
    python-for-wheels = final.callPackage ../packages/python-for-wheels.nix {
      python = final.python314;
    };
    screen-time = final.callPackage ../packages/screen-time.nix {
      inherit (inputs.blood-nix.lib.${final.stdenv.hostPlatform.system}) buildBloodPackage;
    };
    spotifast = withHostNvidia (final.callPackage ../packages/spotifast.nix { });
    stud-gk = final.callPackage ../packages/stud-gk.nix { };
    t3code = final.callPackage ../packages/t3code.nix { };
    telegram-desktop = withHostNvidia (final.callPackage ../packages/telegram-desktop.nix { });
    testgram = final.callPackage ../packages/testgram.nix { };
    tgsend = final.callPackage ../packages/tgsend.nix { };
    tinyasr = final.callPackage ../packages/tinyasr.nix { };
    transcribe-cpp = final.callPackage ../packages/transcribe-cpp.nix { };
    wordcraft = withHostNvidia (final.callPackage ../packages/wordcraft.nix { });
    zen-browser = final.callPackage ../packages/zen-browser.nix { };
  };
in
localPackages
// {
  dotfilesPackages = localPackages;
  elmPackages = prev.elmPackages.overrideScope (
    _: _: {
      elm = unstable.elmPackages.elm;
      elm-test = unstable.elmPackages.elm-test;
    }
  );
  # Reads the GPU load through the host's NVIDIA library.
  btop = withHostNvidia prev.btop;
  gapless = withHostNvidia unstable.gapless;
  legcord = withHostNvidia prev.legcord;
  mistral-vibe = unstable.mistral-vibe;
  mpv = withHostNvidia prev.mpv;
  # The stable release is too old for Qwen4.
  llama-cpp-cuda = withHostNvidia (
    (unstableCuda.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
      meta = old.meta // {
        mainProgram = "llama-server";
      };
    })
  );
  # Use the upstream release until nixpkgs catches up. Take the checksum from
  # https://downloads.claude.ai/claude-code-releases/<version>/manifest.json
  claude-code = prev.claude-code.override {
    manifest = {
      version = "2.1.356";
      platforms.linux-x64.checksum = "556830751c7013615cc6a1effdffc6fa8b6f7e851ac618426c58cc319fff68bc";
    };
  };
  # The versions above and in ../packages are the fallback for these.
  autoUpdating = final.callPackage ../packages/auto-update { inherit (inputs) nixpkgs; };
  chiaki-ng = unstable.chiaki-ng;
  opencode = unstable.opencode;
  photocraft = withHostNvidia unstable.photocraft;
  pi-coding-agent = unstable.pi-coding-agent;
  # Runs the QEMU and glxinfo from Arch, which can use the NVIDIA driver. The links
  # keep the old qemu-img in the Android SDK from coming first in PATH.
  quickemu =
    (unstable.quickemu.override {
      qemu.override =
        _:
        final.runCommand "arch-qemu" { } ''
          mkdir -p "$out/bin"
          ln -s /usr/bin/qemu-{img,system-aarch64,system-x86_64} "$out/bin"
        '';
      mesa-demos = final.emptyDirectory;
    }).overrideAttrs
      (old: {
        # Upstream assumes that Nix's QEMU brings its own smbd.
        postPatch =
          let
            smbd = "-e 's,\\[ -x \"\\$(command -v smbd)\" \\],true,'";
          in
          assert prev.lib.hasInfix smbd old.postPatch;
          prev.lib.replaceStrings [ smbd ] [ "" ] old.postPatch;
      });
  # With its own QEMU, for the PC on NixOS.
  quickemu-nixos = unstable.quickemu;
  # The scene collections on the PC come from OBS 33.
  obs-studio = unstable.obs-studio;
  # Encodes the picture for the iPad with the host's NVENC library.
  sunshine = withHostNvidia prev.sunshine;
  uxplay = withHostNvidia unstable.uxplay;
  zapfast = withHostNvidia unstable.zapfast;
  rar = final.callPackage "${inputs.nixpkgs-unstable}/pkgs/by-name/ra/rar/package.nix" { };
  lazygit = unstable.lazygit;
  # Kept apart: replacing the top-level packages would rebuild Deno, among others.
  unstableLanguages = {
    inherit (unstable)
      bun
      cargo
      clippy
      rust-analyzer
      rustc
      rustfmt
      ;
  };
  uv = unstable.uv;
  # Stable 0.9 cannot read the db.txt history that zoxide 0.11 keeps.
  zoxide = unstable.zoxide;
  jdk24 = java24Packages.temurin-bin-24;
  jetbrains = prev.jetbrains // {
    idea = prev.jetbrains.idea.overrideAttrs (old: {
      # Unpack directly into the output to avoid two 4 GiB copies during installation.
      preUnpack = (old.preUnpack or "") + ''
        mkdir -p "$out"
        cd "$out"
      '';
      postUnpack = (old.postUnpack or "") + ''
        mv "$sourceRoot" "$pname"
        sourceRoot="$out/$pname"
      '';
      installPhase =
        assert prev.lib.hasInfix "cp -a . $out/$pname" old.installPhase;
        prev.lib.replaceStrings
          [ "cp -a . $out/$pname" ]
          [ "# Sources are already installed by unpackPhase." ]
          old.installPhase;
    });
  };
}
