{ lib, pkgs, ... }:

{
  # The home printer, an HP LaserJet MFP M140w, supports driverless IPP. CUPS
  # finds such printers over mDNS and creates a queue when one is used, so no
  # address or driver is configured here. Its network name contains part of the
  # MAC address and must stay out of this public repository.
  # hardware.printers.ensurePrinters would contact the printer during activation
  # and fail away from home.
  services.printing = {
    enable = true;
    # CUPS does the discovery itself. browsed would add a permanent queue for
    # every printer on any network the machine joins.
    browsed.enable = false;
  };

  # Discovery needs only UDP 5353, which this module opens by default.
  services.avahi.enable = true;

  # CUPS resolves the printer's .local name through NSS. nssmdns4 would place
  # mDNS before /etc/hosts and hide .local names from networking.extraHosts.
  system.nssModules = [ pkgs.nssmdns ];
  system.nssDatabases.hosts = lib.mkOrder 999 [ "mdns4_minimal [NOTFOUND=return]" ];
}
