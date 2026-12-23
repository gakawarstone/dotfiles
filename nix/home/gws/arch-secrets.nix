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
