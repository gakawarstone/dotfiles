# Wraps programs so that they install their newest release when they start.
{
  coreutils,
  curl,
  findutils,
  gnugrep,
  jq,
  lib,
  libnotify,
  procps,
  symlinkJoin,
  util-linux,
  writeShellScript,
  writeText,

  nixpkgs,
  claude-code,
  codex-bin,
  t3code,
}:
let
  autoUpdate =
    {
      package,
      # Nix expression for the package. It can use pkgs, version and sha256.
      recipe,
      downloads,
      latestRelease,
      gui ? false,
    }:
    let
      app = package.meta.mainProgram;
      launcher = writeShellScript "${app}-auto-update" ''
        ${lib.toShellVars {
          inherit app downloads;
          name = package.pname;
          gui = lib.optionalString gui "1";
          pinned = "${package}";
          recipe = "${writeText "${app}-latest.nix" ''
            { version, sha256 }:
            let
              pkgs = import ${nixpkgs} {
                system = "x86_64-linux";
                config.allowUnfree = true;
                overlays = [ ];
              };
            in
            ${recipe}
          ''}";
          tools = lib.makeBinPath [
            coreutils
            curl
            findutils
            gnugrep
            jq
            libnotify
            procps
            util-linux
          ];
        }}
        self=@out@/bin/${app}
        latest_release() {
          ${latestRelease}
        }
        ${builtins.readFile ./launch.sh}
      '';
    in
    symlinkJoin {
      inherit (package) pname version meta;
      paths = [ package ];
      postBuild = ''
        rm "$out/bin/${app}"
        substitute ${launcher} "$out/bin/${app}" --replace-fail @out@ "$out"
        chmod +x "$out/bin/${app}"
      '';
    };
in
{
  claude-code = autoUpdate {
    package = claude-code;
    recipe = ''
      pkgs.claude-code.override {
        manifest = {
          inherit version;
          platforms.linux-x64.checksum = sha256;
        };
      }
    '';
    downloads = "claude";
    latestRelease = ''
      local url=https://downloads.claude.ai/claude-code-releases version
      version=$(fetch "$url/latest") &&
        fetch "$url/$version/manifest.json" |
        jq --exit-status --raw-output '"\(.version) \(.platforms["linux-x64"].checksum)"'
    '';
  };

  codex = autoUpdate {
    package = codex-bin;
    recipe = ''
      pkgs.callPackage ${../codex-bin.nix} {
        inherit version;
        hash = "sha256:''${sha256}";
      }
    '';
    downloads = "codex-package-.*";
    latestRelease = ''
      fetch https://api.github.com/repos/openai/codex/releases/latest |
        jq --exit-status --raw-output '
          (.tag_name | ltrimstr("rust-v")) as $version | .assets[]
          | select(.name == "codex-package-x86_64-unknown-linux-musl.tar.gz")
          | "\($version) \(.digest | ltrimstr("sha256:"))"'
    '';
  };

  t3code = autoUpdate {
    package = t3code;
    gui = true;
    recipe = ''
      pkgs.callPackage ${../t3code.nix} {
        inherit version;
        hash = "sha256:''${sha256}";
      }
    '';
    downloads = "T3-Code-Nightly-.*|t3code-.*-extracted";
    # A release without the AppImage is still being uploaded.
    latestRelease = ''
      fetch 'https://api.github.com/repos/pingdotgg/t3code/releases?per_page=5' |
        jq --exit-status --raw-output '
          [ .[] | select(.tag_name | contains("-nightly."))
            | (.tag_name | ltrimstr("v")) as $version | .assets[]
            | select(.name == "T3-Code-Nightly-x86_64.AppImage")
            | "\($version) \(.digest | ltrimstr("sha256:"))" ] | first // empty'
    '';
  };
}
