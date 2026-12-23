{
  config,
  lib,
  pkgs,
  ...
}:
let
  home = config.home.homeDirectory;
  secret = file: {
    sopsFile = ../../secrets + "/${file}";
    format = "binary";
    mode = "0600";
  };
  # Secrets that applications expect at a fixed path.
  linked = {
    wakatime = secret "wakatime.cfg" // {
      path = "${home}/.wakatime.cfg";
    };
    tgsend = secret "tgsend.cfg" // {
      path = "${home}/.config/tgsend/.env";
    };
  };
  gitlab = "gitlab.hs-flensburg.de";
  systemctl = config.systemd.user.systemctlPath;
in
{
  # The laptop declares the same secrets through NixOS in secrets.nix.
  sops = {
    age.keyFile = "${home}/.config/sops/age/keys.txt";
    secrets = linked // {
      git-default-identity = secret "git-default-identity.cfg";
      hsflensburg-identity = secret "hsflensburg-identity.cfg";
      hsflensburg-gitlab = {
        sopsFile = ../../secrets/gitlab-hs-flensburg.json;
        format = "json";
        key = "";
        mode = "0600";
      };
    };
  };

  # On the laptop, git-default-identity is ~/.gitconfig and includes the HS
  # Flensburg identity from /run/secrets. Git ignores that missing path here.
  programs.git.includes = [
    { inherit (config.sops.secrets.git-default-identity) path; }
  ]
  ++
    map
      (pattern: {
        condition = "hasconfig:remote.*.url:${pattern}";
        inherit (config.sops.secrets.hsflensburg-identity) path;
      })
      [
        "https://${gitlab}/**"
        "https://*@${gitlab}/**"
        "git@${gitlab}:*/**"
        "ssh://git@${gitlab}/**"
        "ssh://git@${gitlab}:*/**"
      ];

  # Without the key, skip the service instead of leaving it failed.
  systemd.user.services.sops-nix.Unit.ConditionPathExists = config.sops.age.keyFile;

  # The original step ignores DRY_RUN and may run before the unit is known.
  home.activation.sops-nix = lib.mkForce (
    lib.hm.dag.entryAfter [ "reloadSystemd" ] ''
      systemdStatus=$(${systemctl} --user is-system-running 2>&1 || true)
      if [[ $systemdStatus == running || $systemdStatus == degraded ]]; then
        run ${systemctl} --user restart sops-nix.service
      else
        echo "The secrets are decrypted at the next login"
      fi
      unset systemdStatus
    ''
  );

  # sops-nix deletes an existing file before it creates its link.
  home.activation.checkSecretTargets = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    ${pkgs.bash}/bin/bash ${./check-secret-targets.sh} ${
      lib.escapeShellArgs (
        [
          config.sops.age.keyFile
          config.sops.defaultSymlinkPath
        ]
        ++ map (entry: entry.path) (builtins.attrValues linked)
      )
    }
  '';
}
