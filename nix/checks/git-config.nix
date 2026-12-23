# Both machines must choose the right identity and never store GitHub tokens.
{
  pkgs,
  hosts,
  homes,
}:
let
  arch = homes."gws@arch".config;
  laptop = hosts.gklaptop.config.home-manager.users.gws;
  secrets = arch.sops.defaultSymlinkPath;
in
pkgs.runCommand "git-config" { nativeBuildInputs = [ pkgs.git ]; } ''
  export HOME="$PWD/home" XDG_CONFIG_HOME="$PWD/home/.config" GIT_CONFIG_NOSYSTEM=1
  mkdir -p "$XDG_CONFIG_HOME/git" secrets
  git init -q repo

  email() {
    git -C repo config --unset-all remote.origin.url || true
    git -C repo config remote.origin.url "$1"
    git -C repo config user.email
  }
  approve() {
    printf 'protocol=https\nhost=%s\nusername=user\npassword=test\n\n' "$1" | git credential approve
  }

  # The decrypted laptop file includes a path that does not exist on Arch.
  cat > secrets/git-default-identity <<'END'
  [user]
    name = Default
    email = default@example.org
  [credential]
    helper = store
  [includeIf "hasconfig:remote.*.url:https://gitlab.hs-flensburg.de/**"]
    path = /run/secrets/hsflensburg-identity
  END
  printf '[user]\n  email = hsfl@example.org\n' > secrets/hsflensburg-identity

  sed "s|${secrets}|$PWD/secrets|g" ${
    arch.xdg.configFile."git/config".source
  } > "$XDG_CONFIG_HOME/git/config"
  test "$(email https://github.com/user/repo.git)" = default@example.org
  for url in https://gitlab.hs-flensburg.de/group/repo.git \
    https://oauth2@gitlab.hs-flensburg.de/group/sub/repo.git \
    git@gitlab.hs-flensburg.de:group/repo.git \
    git@gitlab.hs-flensburg.de:group/sub/repo.git \
    ssh://git@gitlab.hs-flensburg.de/group/repo.git \
    ssh://git@gitlab.hs-flensburg.de:22028/group/repo.git; do
    test "$(email "$url")" = hsfl@example.org
  done
  for host in github.com gist.github.com gitlab.hs-flensburg.de; do
    approve "$host"
  done
  test ! -e "$HOME/.git-credentials"

  # The GitLab helper answers for its own host only.
  printf '{"username": "oauth2", "token": "test"}' > secrets/hsflensburg-gitlab
  credentials=$(git config --file "$XDG_CONFIG_HOME/git/config" --get-all include.path | tail -n 1)
  helper=$(git config --file "$credentials" --get-all credential.https://gitlab.hs-flensburg.de.helper | tail -n 1)
  sed "s|${secrets}|$PWD/secrets|g" "$helper" > helper
  test "$(printf 'protocol=https\nhost=gitlab.hs-flensburg.de\n' | bash helper get)" = "$(printf 'username=oauth2\npassword=test')"
  test -z "$(printf 'protocol=https\nhost=example.org\n' | bash helper get)"

  # Before sops-nix runs, a commit must fail instead of guessing an identity.
  rm -r secrets
  if git -C repo commit -q --allow-empty -m test; then exit 1; fi

  # The laptop keeps the decrypted file as ~/.gitconfig.
  cp ${laptop.xdg.configFile."git/config".source} "$XDG_CONFIG_HOME/git/config"
  test "$(git config core.editor)" = nvim
  printf '[user]\n  email = laptop@example.org\n' > "$HOME/.gitconfig"
  test "$(email https://github.com/user/repo.git)" = laptop@example.org
  touch "$out"
''
