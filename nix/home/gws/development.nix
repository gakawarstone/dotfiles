{ pkgs, ... }:
{
  home.packages = with pkgs; [
    postgresql
    elmPackages.elm
    elmPackages.elm-format
    elmPackages.elm-language-server
    elmPackages.elm-test
    jetbrains.idea
    wakatime-cli
    autoUpdating.t3code
  ];
}
