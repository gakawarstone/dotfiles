{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [
    ./secrets.nix
    ../../modules/services/pass.nix
    inputs.home-manager.nixosModules.home-manager
  ];

  users.users.gws = {
    isNormalUser = true;
    description = "gws";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    shell = pkgs.fish;
  };
  programs.fish.enable = true;
  # Spotifast downloads Soloist as an ordinary Linux binary.
  programs.nix-ld.enable = true;
  # T3 Code downloads chrome-headless-shell, which needs these.
  programs.nix-ld.libraries = with pkgs; [
    alsa-lib
    at-spi2-atk
    dbus
    expat
    glib
    libgbm
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    nspr
    nss
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = {
      nvimSource = inputs.nvim;
    };
    backupFileExtension = "hm-bak";
    sharedModules = [
      inputs.gkstack.homeManagerModules.default
    ];
    users.gws = import ./profiles/laptop.nix;
  };

  # The laptop has Neovim through Home Manager; other hosts keep the Vim default.
  environment.variables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
  };

  systemd.tmpfiles.rules = [
    "d ${config.users.users.gws.home}/.config 0755 gws users -"
    "d ${config.users.users.gws.home}/Images 0755 gws users -"
  ];
}
