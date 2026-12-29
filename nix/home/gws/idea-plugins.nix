{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dotfiles.ideaPlugins;
  plugin =
    {
      name,
      url,
      hash,
      directory,
    }:
    pkgs.runCommand name
      {
        nativeBuildInputs = [ pkgs.unzip ];
        src = pkgs.fetchurl { inherit url hash; };
      }
      ''
        unzip -q "$src" -d unpacked
        mv "unpacked/${directory}" "$out"
      '';
  ideaVim = plugin {
    name = "ideavim-2.48.1";
    url = "https://plugins.jetbrains.com/files/164/1207489/IdeaVIM-2.48.1.zip";
    hash = "sha256-2n8P6FzPNRc258JWRg2eiFTMa1e2L4JNbRi158h5vDY=";
    directory = "IdeaVIM";
  };
  catppuccin = plugin {
    name = "catppuccin-jetbrains-3.6.2";
    url = "https://plugins.jetbrains.com/files/18682/1215235/Catppuccin_Theme-3.6.2.zip";
    hash = "sha256-wDP00X+zworiq+IWYmv3C0IuwdPpZS6nXf3qBwEDhiI=";
    directory = "Catppuccin Theme";
  };
  pluginDir = ".local/share/JetBrains/${cfg.profile}";
  seedVmOptions = pkgs.writeShellApplication {
    name = "seed-idea-vm-options";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      directory=$1
      target="$directory/idea64.vmoptions"
      if [[ -e "$target" || -L "$target" ]]; then
        exit 0
      fi

      umask 077
      mkdir -p -- "$directory"
      staged=$(mktemp -- "$directory/.vmoptions.XXXXXX")
      trap 'rm -f -- "$staged"' EXIT
      cat ${../../../configs/idea/.config/JetBrains/IntelliJIdea2026.2/idea64.vmoptions} > "$staged"
      mv -T --update=none -- "$staged" "$target"
    '';
  };
in
{
  options.dotfiles.ideaPlugins = {
    profile = lib.mkOption {
      type = lib.types.str;
      default = "IdeaIC2026.2";
      description = "Directory of the IDEA version below ~/.config/JetBrains. It depends on the edition.";
    };
    ideaVim = lib.mkEnableOption "IdeaVim for IntelliJ IDEA 2026.2 on the PC";
    catppuccin = lib.mkEnableOption "Catppuccin for IntelliJ IDEA 2026.2 on the PC";
  };

  config.home.file = lib.mkMerge [
    (lib.mkIf cfg.ideaVim { "${pluginDir}/IdeaVIM".source = ideaVim; })
    (lib.mkIf cfg.catppuccin { "${pluginDir}/Catppuccin Theme".source = catppuccin; })
  ];

  config.home.activation.seedIdeaVmOptions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe seedVmOptions} ${lib.escapeShellArg "${config.xdg.configHome}/JetBrains/${cfg.profile}"}
  '';
}
