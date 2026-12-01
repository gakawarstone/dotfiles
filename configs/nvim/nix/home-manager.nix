{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.gakawarstone-nvim;
  tools = import ./tools.nix { inherit pkgs; };
  toolNames = lib.types.listOf (lib.types.enum tools.availableTools);
in
{
  options.programs.gakawarstone-nvim = {
    enable = lib.mkEnableOption "the gakawarstone Neovim configuration";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.neovim;
      defaultText = lib.literalExpression "pkgs.neovim";
      description = "Neovim package to install.";
    };

    tools = {
      include = lib.mkOption {
        type = lib.types.nullOr toolNames;
        default = null;
        example = [
          "lua-language-server"
          "stylua"
        ];
        description = "Names of bundled tools to include. Null selects the full bundle.";
      };

      exclude = lib.mkOption {
        type = toolNames;
        default = [ ];
        example = [ "kotlin-language-server" ];
        description = "Names of bundled tools to exclude, even if they are selected by tools.include.";
      };
    };

    extraPackages = lib.mkOption {
      type = with lib.types; listOf package;
      default = [ ];
      example = lib.literalExpression "with pkgs; [ jdt-language-server ]";
      description = "Language servers, formatters, and other executables to add to PATH.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      (pkgs.writeShellApplication {
        name = "nvim";
        runtimeInputs = [ cfg.package ] ++ cfg.extraPackages ++ [ (tools.override cfg.tools) ];
        text = ''
          export NVIM_NIX=1
          exec ${cfg.package}/bin/nvim "$@"
        '';
      })
      pkgs.curl
      pkgs.fd
      pkgs.gcc
      pkgs.git
      pkgs.gnumake
      pkgs.lazygit
      pkgs.nodejs
      pkgs.ripgrep
      pkgs.tree-sitter
      pkgs.unzip
      pkgs.wakatime-cli
    ]
    ++ cfg.extraPackages;

    xdg.configFile."nvim".source = lib.cleanSource ../.;
  };
}
