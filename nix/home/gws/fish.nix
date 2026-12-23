{ pkgs, ... }:
let
  # The themes are only made available: `fish_config theme choose` picks one.
  catppuccin = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "fish";
    rev = "5fc5ae9c2ec22eb376cb03ce76f0d262a38960f3";
    hash = "sha256-3KNWYXfOMzZovdjwjBpjSH8cVlD4CO2QmQcCyQE4Dac=";
  };
in
{
  # Keep initialization in the shared fish config, not in HM-generated conf.d.
  home.packages = with pkgs; [
    fish
    starship
    zoxide
  ];

  xdg.configFile."fish/themes" = {
    source = "${catppuccin}/themes";
    recursive = true;
  };
}
