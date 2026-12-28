{ lib, pkgs, ... }:
let
  iptables = "${lib.getExe' pkgs.iptables "iptables"} -w";
in
{
  virtualisation.waydroid = {
    enable = true;
    # The default package prefers iptables-legacy, which this kernel does not
    # support. nftables works next to the iptables-nft rules of the firewall.
    package = pkgs.waydroid-nftables;
  };

  # "waydroid session start" and the app launchers start it over D-Bus.
  systemd.services.waydroid-container.wantedBy = lib.mkForce [ ];

  # Waydroid may open connections and receive the replies, whether the default
  # policy of FORWARD is DROP (Docker sets it on Arch) or ACCEPT. This also runs
  # when systemd restarts Docker after a crash. "-" keeps Docker running if a
  # rule fails.
  systemd.services.docker.serviceConfig.ExecStartPost =
    "-"
    + pkgs.writeShellScript "docker-allow-waydroid" ''
      # Each rule goes to the top, so the last one is checked first.
      insert() {
        ${iptables} -D DOCKER-USER "$@" 2>/dev/null
        ${iptables} -I DOCKER-USER "$@"
      }
      insert -o waydroid0 -j DROP
      insert -o waydroid0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
      insert -i waydroid0 -j ACCEPT
    '';
}
