{ ... }:
{
  imports = [
    ./minimal.nix
    ../modules/system/fonts.nix
    ../modules/services/audio.nix
    ../modules/services/printing.nix
  ];

  nixpkgs.config.allowUnfree = true;
}
