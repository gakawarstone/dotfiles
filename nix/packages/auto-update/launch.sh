# shellcheck shell=bash
# Installs the newest release of a program, then starts it. default.nix defines:
#   app         command name
#   name        Nix package name
#   gui         title of the notifications of a desktop program, or empty
#   deferred    1 to always update in the background, for the next start
#   pinned      package built from this repository
#   recipe      Nix file that builds the package from a version and its SHA-256
#   downloads   regular expression for the names of build inputs to delete afterwards
#   tools       PATH for this script only
#   latest_release   prints the newest version and its SHA-256
set -euo pipefail

original_path=$PATH
PATH=$tools:$PATH
state=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/auto-update
mkdir -p "$state"

# The curl options for a desktop program also cover Wi-Fi that is still connecting at login.
fetch() {
  local retry=()
  [[ -z $gui ]] || retry=(--retry 5 --retry-delay 2 --retry-all-errors --retry-max-time 10)
  curl --fail --silent --show-error --location --connect-timeout 3 --max-time 10 "${retry[@]}" "$1"
}

version_of() {
  local base=${1##*/}
  echo "${base#*-"$name"-}"
}

is_newer() {
  [[ $1 != "$2" && $(printf '%s\n' "$1" "$2" | sort --version-sort | tail -n 1) == "$1" ]]
}

# The repository wins once it catches up with the installed update.
installed() {
  local update
  if update=$(readlink "$state/$app") && [[ -x $update/bin/$app ]] &&
    is_newer "$(version_of "$update")" "$(version_of "$pinned")"; then
    echo "$update"
  else
    echo "$pinned"
  fi
}

say() {
  echo "$app: $1" >&2
  [[ -z $gui ]] || notify-send --app-name "$gui" "$gui" "$1" || true
}

# Returns a failure only if a newer release exists and cannot be installed.
update() (
  exec 9> "$state/$app.lock"
  flock ${background:+--nonblock} 9 || exit 0

  if ! release=$(latest_release) || ! read -r version sha256 <<< "$release" ||
    [[ ! $version =~ ^[0-9][0-9A-Za-z.-]*$ || ! $sha256 =~ ^[0-9a-f]{64}$ ]]; then
    echo "$app: cannot check for updates" >&2
    exit 0
  fi
  old=$(installed)
  is_newer "$version" "$(version_of "$old")" || exit 0

  say "Updating to $version"
  nix --extra-experimental-features nix-command build --file "$recipe" \
    --argstr version "$version" --argstr sha256 "$sha256" --out-link "$state/$app" || exit 1
  [[ -z $deferred ]] || say "$version is ready for the next start"

  # Releases are large and frequent, so do not leave them to the weekly cleanup.
  # Nix refuses to delete a version that is still running.
  new=$(readlink "$state/$app")
  mapfile -t garbage < <(nix-store --query --requisites "$(nix-store --query --deriver "$new")" |
    grep --extended-regexp -- "-($downloads)\.drv$" | xargs --no-run-if-empty nix-store --query --outputs)
  [[ $old == "$pinned" ]] || garbage+=("$old")
  for path in "${garbage[@]}"; do
    [[ ! -e $path ]] || nix-store --delete "$path" &> /dev/null || true
  done
)

background=${DOTFILES_BACKGROUND_UPDATE:-}
if [[ -n $background ]]; then
  # Pipes inherited from the caller must close together with the program.
  for fd in "/proc/$$/fd"/*; do
    fd=${fd##*/}
    ((fd <= 2 || fd == 255)) || eval "exec $fd>&-"
  done
  update || say "Update failed, see $state/$app.log"
  exit
fi

run() {
  PATH=$original_path
  exec "$1/bin/$app" "${@:2}"
}

[[ -z ${DOTFILES_PINNED:-} ]] || run "$pinned" "$@"

if [[ -n $gui && -z $deferred ]]; then
  # A second start only passes a link to the running window.
  if ! pgrep --euid "$EUID" --full "/lib/$app/$app( $app://[^ ]*)?$" > /dev/null; then
    export T3CODE_DESKTOP_LAUNCHER_PATH=$self
    update 2> "$state/$app.log" || say "Update failed, see $state/$app.log"
  fi
elif [[ -z $deferred && -t 0 && -t 2 ]]; then
  # Ctrl-C stops the update and starts the installed version.
  trap : INT
  update || say "Update failed, starting the installed version"
  trap - INT
elif [[ -z $(find "$state/$app.checked" -mmin -60 2> /dev/null) ]]; then
  # Scripts and T3 Code expect an answer at once, so they get the update next time.
  touch "$state/$app.checked"
  DOTFILES_BACKGROUND_UPDATE=1 setsid --fork "$self" < /dev/null &> "$state/$app.log"
fi

run "$(installed)" "$@"
