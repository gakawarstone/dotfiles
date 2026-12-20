#!/usr/bin/env bash
set -euo pipefail

cache=${XDG_CACHE_HOME:-"${HOME:?}/.cache"}
gradle=${GRADLE_USER_HOME:-"$HOME/.gradle"}

clear_if_idle() {
    local app=$1 processes=$2
    shift 2
    if pgrep -u "$UID" -x "$processes" >/dev/null; then
        echo "Skipping $app caches while $app is running."
    elif [[ $? == 1 ]]; then
        rm -rf -- "$@"
    else
        echo "Cannot check running processes. Skipping $app caches." >&2
    fi
}

clear_if_idle Gradle 'java|gradle|gradlew' "$gradle/caches" "$gradle/wrapper/dists"
# Keep LocalHistory, plugins, settings and projects.
clear_if_idle IntelliJ 'idea|idea64|java' "$cache"/JetBrains/IntelliJIdea*/{index,caches,jcef_cache}
clear_if_idle npm 'npm.*|npx.*' "$HOME/.npm/_cacache"
clear_if_idle uv 'uv|uvx' "$cache/uv"
clear_if_idle Yarn 'yarn.*' "$cache/yarn"
