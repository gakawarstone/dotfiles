# Разбор пакетов pacman на рабочем ПК

Список решений по пакетам. Пакет получает отметку, когда решение выполнено.

На 27.12.2026 установлены 261 явный пакет из репозиториев Arch, 3 чужих пакета и
143 зависимости, которые никому не нужны.

## Решения

| Пакеты | Решение | Состояние |
| --- | --- | --- |
| `bat` `btop` `fd` `lazygit` `opencode` `uv` `yazi` `zoxide` | Удалить из pacman, оставить версии из Nix | Готово 27.12.2026. Ярлыки PS5 на ПК запускают `uv` из `PATH` |
| `foot` `jq` `git-delta` | Удалить из pacman, оставить версии из Nix. PortProton находит `jq` через `PATH` | Готово 27.12.2026 |
| `hyprshot` `diffnav` | Удалить, не используются. `grim` и `slurp` остались из Nix | Готово 27.12.2026 |
| `mpv` | Удалить из pacman, оставить версию из Nix | Готово 27.12.2026 |
| `termusic` | Удалить, не используется. Кодеки `gst-libav` и `gst-plugins-ugly` пока остались для Amberol и GNOME Music | Готово 27.12.2026 |
| `waybar` `rofi` `dunst` `hyprlauncher` `fuzzel` | Удалить, их заменили Quickshell и `wofi` | Готово 27.12.2026 |
| `picom` `wmname` `x11vnc` `xorg-xwd` `xf86-video-dummy` `xorg-server-devel` | Удалить, остались от X11. `xorg-server` нужен SDDM | Готово 27.12.2026 |
| `alacritty` `kitty` `ghostty` | Удалить, основной терминал `foot` из Nix. Ярлык Neovim переведён на `foot` | Готово 27.12.2026 |
| DWM: `dwm` `dmenu` `st` `slstatus` `stest`, собраны вручную | Удалить программы, сборку, `~/.xinitrc`, пункт на экране входа и `packages/dwm` | Готово 27.12.2026 |
| `tmux` `ranger` `nnn` `vis` | Удалить, их заменили `herdr`, `yazi` и Neovim | Готово 27.12.2026 |
| `qutebrowser` `luakit` | Удалить вместе с данными в домашней папке | Готово 27.12.2026 |
