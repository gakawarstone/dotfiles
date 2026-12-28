{ lib, ... }:
let
  interfaces = [
    "eno1"
    "wlp8s0"
  ];
in
{
  networking.hostName = "gkpc";

  networking.hosts = {
    "192.168.178.29" = [ "redmi" ];
    "192.168.178.90" = [ "raspberry" ];
  };

  # Ethernet and Wi-Fi are in the same subnet. Without this, the PC answers ARP
  # requests for one address on the other interface, and Remote Play from the PS5
  # loses its wired route. See configs/ps5-pro/README.md.
  boot.kernel.sysctl = lib.mergeAttrsList (
    map (name: {
      "net.ipv4.conf.${name}.arp_ignore" = 1;
      "net.ipv4.conf.${name}.arp_announce" = 2;
    }) interfaces
  );

  # Arch runs without a firewall. Ports that Docker publishes bypass this one.
  networking.firewall = {
    # Containers reach servers on the PC through host.docker.internal.
    trustedInterfaces = [
      "docker0"
      "br-+"
    ];
    interfaces = lib.genAttrs interfaces (_: {
      allowedTCPPorts = [
        3773 # T3 Code
        53317 # LocalSend
        # Sunshine for the iPad. Its web interface on 47990 stays local.
        47984
        47989
        48010
      ];
      allowedUDPPorts = [
        4242 # Lan Mouse
        53317 # LocalSend
      ];
      allowedUDPPortRanges = [
        {
          # Sunshine
          from = 47998;
          to = 48000;
        }
      ];
    });
  };

  # Keys only, as on Arch.
  services.openssh.settings = {
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
  };
}
