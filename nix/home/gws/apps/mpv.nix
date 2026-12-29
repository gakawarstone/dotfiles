{ pkgs, ... }:
{
  programs.mpv = {
    enable = true;
    config.hwdec = "auto-safe";
    # Keep the legacy script options separate. The Rust plugin reads sponsorblock.toml.
    scriptOpts.sponsorblock.categories = "sponsor,selfpromo,interaction,outro";
  };

  # On Arch, use switch -b mpv-backup for the first activation with unmanaged files.
  xdg.configFile."mpv/scripts/sponsorblock.so".source =
    "${pkgs.mpv-sponsorblock}/lib/libmpv_sponsorblock.so";
  xdg.configFile."mpv/sponsorblock.toml".text = ''
    server_address = "https://sponsor.ajay.app"
    categories = ["sponsor", "intro", "preview"]
    action_types = ["skip"]
    privacy_api = false
    domains = ["piped.kavin.rocks", "invidious.kavin.rocks"]
    skip_notice = false
  '';
}
