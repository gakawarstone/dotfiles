{ pkgs, ... }:
let
  sponsorblock = pkgs.rustPlatform.buildRustPackage {
    pname = "mpv-sponsorblock";
    version = "2.2.0";
    src = pkgs.fetchFromGitHub {
      owner = "TheCactusVert";
      repo = "mpv-sponsorblock";
      rev = "981531b496e137a34f5dad9b81a7ba2f5b212f5c";
      hash = "sha256-vuBcF7/obaQRlIzd3nhc2g2/WmzYl2vzG3tqnzA0mJI=";
    };
    cargoHash = "sha256-ApqSp6zNdIs4dYBX0gm+kjLEpME3Kl2jeVDxJ8i3DZA=";
    nativeBuildInputs = [ pkgs.rustPlatform.bindgenHook ];
    buildInputs = [ pkgs.mpv-unwrapped ];
  };
in
{
  programs.mpv = {
    enable = true;
    config.hwdec = "auto-safe";
    # Keep the legacy script options separate. The Rust plugin reads sponsorblock.toml.
    scriptOpts.sponsorblock.categories = "sponsor,selfpromo,interaction,outro";
  };

  # On Arch, use switch -b mpv-backup for the first activation with unmanaged files.
  xdg.configFile."mpv/scripts/sponsorblock.so".source = "${sponsorblock}/lib/libmpv_sponsorblock.so";
  xdg.configFile."mpv/sponsorblock.toml".text = ''
    server_address = "https://sponsor.ajay.app"
    categories = ["sponsor", "intro", "preview"]
    action_types = ["skip"]
    privacy_api = false
    domains = ["piped.kavin.rocks", "invidious.kavin.rocks"]
    skip_notice = false
  '';
}
