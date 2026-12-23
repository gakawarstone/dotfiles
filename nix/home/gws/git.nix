{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  host = "gitlab.hs-flensburg.de";
  # NixOS decrypts the laptop's secrets, Home Manager those of the Arch PC.
  secrets = if osConfig == null then config.sops.secrets else osConfig.sops.secrets;
  credentialHelper = pkgs.writeShellScript "hsflensburg-git-credential" ''
    [ "''${1:-}" = get ] || exit 0

    protocol=
    host=
    while IFS='=' read -r key value; do
      case "$key" in
        protocol) protocol=$value ;;
        host) host=$value ;;
      esac
    done
    [ "$protocol" = https ] && [ "$host" = ${host} ] || exit 0

    ${pkgs.jq}/bin/jq -er '
      select((.username | type == "string" and length > 0 and (contains("\n") | not) and (contains("\r") | not)) and
             (.token | type == "string" and length > 0 and (contains("\n") | not) and (contains("\r") | not))) |
      "username=\(.username)\npassword=\(.token)"
    ' ${secrets.hsflensburg-gitlab.path}
  '';
  # The empty value drops helpers configured earlier, such as a plaintext store.
  only = helper: {
    helper = [
      ""
      helper
    ];
  };
  github = only "${lib.getExe pkgs.gh} auth git-credential";
in
{
  home.packages = [ pkgs.glab ];

  programs.git = {
    enable = true;
    # Both machines already have Git from the system.
    package = null;
    settings = {
      color.ui = "auto";
      core.editor = "nvim";
      # Fail instead of inventing user@host while the identity is not decrypted.
      user.useConfigOnly = true;
    };
    # Last, so that the resets also cover the decrypted identity files.
    includes = lib.mkAfter [
      {
        contents.credential = {
          "https://github.com" = github;
          "https://gist.github.com" = github;
          "https://${host}" = only "${credentialHelper}";
        };
      }
    ];
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
  };
}
