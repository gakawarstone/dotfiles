# PATH is ordered only here: wrappers in ~/.local/bin, then Nix, then tools with
# their own installers, then the system. Directories that `nix shell` or a
# virtualenv put before the Nix profile keep their place.
set -l wrappers $HOME/.local/bin
set -l nix_bins $HOME/.nix-profile/bin /etc/profiles/per-user/$USER/bin \
    /nix/var/nix/profiles/default/bin /run/current-system/sw/bin
set -l tools $HOME/.npm-global/bin $HOME/.bun/bin $HOME/.dotnet/tools $HOME/.cargo/bin
if test -d $HOME/.local/share/android-sdk
    set -gx ANDROID_HOME $HOME/.local/share/android-sdk
    set -a tools $ANDROID_HOME/{platform-tools,emulator,cmdline-tools/latest/bin}
end
# Vendor scripts on Arch (pnpm, ROCm) add theirs through fish_user_paths.
for dir in $fish_user_paths
    contains -- $dir $wrappers $nix_bins $tools; or set -a tools $dir
end
set -l first
set -l last
for dir in $PATH
    contains -- $dir $wrappers $tools $first $last; and continue
    set -a last $dir
    if contains -- $dir $nix_bins
        set -a first $last
        set last
    end
end
for dir in $nix_bins
    test -d $dir; and not contains -- $dir $first; and set -a first $dir
end
set -gx PATH $wrappers $first $tools $last

# Programs built with the .NET SDK from Nix look for its runtime here.
for dir in $nix_bins
    if test -d $dir/../share/dotnet
        set -gx DOTNET_ROOT (path normalize $dir/../share/dotnet)
        break
    end
end
# The Node.js directory in the Nix store is read-only.
set -gx NPM_CONFIG_PREFIX $HOME/.npm-global

set fish_greeting

export EDITOR=nvim
set -gx PI_SKIP_VERSION_CHECK 1
set -gx PI_TELEMETRY 0

alias c clear
alias n nvim
alias py python3
alias xo xdg-open
alias lg lazygit
alias oo opencode
alias cluna "codex --model gpt-6-luna -c model_reasoning_effort=xhigh"
alias csol "codex --model gpt-6.1-sol -c model_reasoning_effort=high"
alias wgu "sudo wg-quick up wg0"
alias wgd "sudo wg-quick down wg0"
alias cat bat

function a
    set tmp (mktemp -t "yazi-cwd.XXXXXX")
    yazi $argv --cwd-file="$tmp"
    if set cwd (command cat -- "$tmp"); and [ -n "$cwd" ]; and [ "$cwd" != "$PWD" ]
        builtin cd -- "$cwd"
    end
    rm -f -- "$tmp"
end

if test -f $HOME/.env.fish
    source $HOME/.env.fish
end
zoxide init fish | source

# bun
set --export BUN_INSTALL "$HOME/.bun"

# starship
starship init fish | source
