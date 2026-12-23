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
  # Telegram skips data written by a newer version, so an older build looks logged
  # out. The PC's data comes from 7.5.4: build that until nixpkgs provides it.
  telegram-desktop =
    let
      upstream = unstable.telegram-desktop;
      # 7.5.4 calls functions that the packaged version lacks.
      tinyasr = unstable.tinyasr.overrideAttrs {
        version = "0-unstable-2026-12-10";
        src = unstable.fetchFromGitHub {
          owner = "dkaraush";
          repo = "tinyasr";
          rev = "bd8e59900de75a18ce1dc0041d6afb703a53c117";
          hash = "sha256-LvX03ssQWJW4chY10gZCXBX+9XTiqAW1NRaUNPkc16M=";
        };
      };
    in
    if final.lib.versionAtLeast upstream.version "7.5.4" then
      upstream
    else
      upstream.override {
        unwrapped = (upstream.unwrapped.override { inherit tinyasr; }).overrideAttrs (
          finalAttrs: old: {
            version = "7.5.4";
            src = unstable.fetchFromGitHub {
              owner = "telegramdesktop";
              repo = "tdesktop";
              tag = "v${finalAttrs.version}";
              fetchSubmodules = true;
              hash = "sha256-vOXTihFfhmasCY24KZi+3meZ2Y278gE2X8MeW0LdU/I=";
            };
            cargoDeps = unstable.rustPlatform.fetchCargoVendor {
              inherit (finalAttrs)
                pname
                version
                src
                cargoRoot
                ;
              hash = "sha256-LTUfEx0W4Zse7n8Yuvo6M8xz1qaw138JEifl5MsBbfI=";
            };
          }
        );
      };
  localPackages = {
    ardia = withHostNvidia (final.callPackage ../packages/ardia.nix { });
    chatgpt-linux = final.callPackage ../packages/chatgpt-linux.nix { };
    chiller = withHostNvidia (final.callPackage ../packages/chiller { });
    codex-bin = unstable.callPackage ../packages/codex-bin.nix { };
    deckcraft = withHostNvidia (final.callPackage ../packages/deckcraft.nix { });
    figcraft = final.callPackage ../packages/figcraft.nix { };
    gkpager = final.callPackage ../packages/gkpager { };
    gridcraft = withHostNvidia (final.callPackage ../packages/gridcraft.nix { });
    helium = final.callPackage ../packages/helium.nix { };
    helvetica-255 = final.callPackage ../packages/helvetica-255.nix { };
    herdr = final.callPackage ../packages/herdr.nix { };
    herdr-app = withHostNvidia (final.callPackage ../packages/herdr-app.nix { });
    klartext = final.callPackage ../packages/klartext.nix { };
    kotlin-lsp = final.callPackage ../packages/kotlin-lsp.nix { };
    localsend-catppuccin =
      inputs.nixpkgs-localsend.legacyPackages.${final.stdenv.hostPlatform.system}.callPackage
        ../packages/localsend.nix
        { };
    mailcraft = final.callPackage ../packages/mailcraft.nix { };
    omaenergy = final.callPackage ../packages/omaenergy.nix { };
    spotifast = withHostNvidia (final.callPackage ../packages/spotifast.nix { });
    stud-gk = final.callPackage ../packages/stud-gk.nix { };
    t3code = final.callPackage ../packages/t3code.nix { };
    testgram = final.callPackage ../packages/testgram.nix { };
    tgsend = final.callPackage ../packages/tgsend.nix { };
    wordcraft = withHostNvidia (final.callPackage ../packages/wordcraft.nix { });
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
  gapless = withHostNvidia unstable.gapless;
  legcord = withHostNvidia prev.legcord;
  telegram-desktop = withHostNvidia telegram-desktop;
  mistral-vibe = unstable.mistral-vibe;
  # The stable release is too old for Qwen4.
  llama-cpp-cuda = withHostNvidia (
    (unstableCuda.llama-cpp.override { cudaSupport = true; }).overrideAttrs (old: {
      meta = old.meta // {
        mainProgram = "llama-server";
      };
    })
  );
  opencode = unstable.opencode;
  pi-coding-agent = unstable.pi-coding-agent;
  zapfast = withHostNvidia unstable.zapfast;
  rar = final.callPackage "${inputs.nixpkgs-unstable}/pkgs/by-name/ra/rar/package.nix" { };
  lazygit = unstable.lazygit;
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
