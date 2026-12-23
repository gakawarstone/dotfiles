{
  config,
  lib,
  pkgs,
  ...
}:
let
  mkDevice =
    device:
    let
      label = if device == "iphone" then "Iphone" else "Ipad";
      source = ../../../../configs + "/sunshine-${device}";
      configDir = "${config.xdg.configHome}/sunshine-${device}";
      conf = pkgs.writeText "sunshine-${device}.conf" ''
        ${builtins.readFile (source + /sunshine.conf)}
        file_apps = ${configDir}/apps.json
        file_state = ${configDir}/sunshine_state.json
        log_path = ${configDir}/sunshine.log
        pkey = ${configDir}/credentials/cakey.pem
        cert = ${configDir}/credentials/cacert.pem
      '';
      # Interpolation makes the generation depend on the file. With toString, a
      # current Nix leaves it out, and activation fails.
      apps = "${source + /apps.json}";
      template = "sunshine-managed/${device}";
      previousTemplate = "${lib.removePrefix "${config.home.homeDirectory}/" config.xdg.dataHome}/${template}";
      command = mode: ''
        sunshineTemplate=${lib.escapeShellArg previousTemplate}
        PATH=${
          lib.makeBinPath [
            pkgs.coreutils
            pkgs.diffutils
            pkgs.util-linux
          ]
        }:$PATH \
          ${pkgs.bash}/bin/bash ${../sync-sunshine-config.sh} ${mode} ${device} \
          ${lib.escapeShellArg configDir} ${lib.escapeShellArg conf} \
          ${lib.escapeShellArg apps} "''${oldGenPath:+$oldGenPath/home-files/$sunshineTemplate}" /usr/bin/systemctl
      '';
    in
    {
      # Keep generated templates distinct from private pairing and log data.
      xdg.dataFile."${template}/sunshine.conf".source = conf;
      xdg.dataFile."${template}/apps.json".source = apps;

      home.activation."checkSunshine${label}" = lib.hm.dag.entryBefore [ "checkLinkTargets" ] (
        command "check"
      );
      home.activation."checkSunshine${label}Templates" = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
        ${pkgs.bash}/bin/bash ${../check-sunshine-templates.sh} ${lib.escapeShellArg "${config.xdg.dataHome}/sunshine-managed/${device}"} ${device}
      '';
      home.activation."syncSunshine${label}" = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ -z "''${DRY_RUN:-}" ]; then
          ${command "apply"}
        fi
      '';
    };
in
{
  imports = map mkDevice [
    "iphone"
    "ipad"
  ];
}
