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
| `termusic` | Удалить, не используется. | Готово 27.12.2026 |
| `waybar` `rofi` `dunst` `hyprlauncher` `fuzzel` | Удалить, их заменили Quickshell и `wofi` | Готово 27.12.2026 |
| `picom` `wmname` `x11vnc` `xorg-xwd` `xf86-video-dummy` `xorg-server-devel` | Удалить, остались от X11. `xorg-server` нужен SDDM | Готово 27.12.2026 |
| `alacritty` `kitty` `ghostty` | Удалить, основной терминал `foot` из Nix. Ярлык Neovim переведён на `foot` | Готово 27.12.2026 |
| DWM: `dwm` `dmenu` `st` `slstatus` `stest`, собраны вручную | Удалить программы, сборку, `~/.xinitrc`, пункт на экране входа и `packages/dwm` | Готово 27.12.2026 |
| `tmux` `ranger` `nnn` `vis` | Удалить, их заменили `herdr`, `yazi` и Neovim | Готово 27.12.2026 |
| `qutebrowser` `luakit` | Удалить вместе с данными в домашней папке | Готово 27.12.2026 |
| `vivaldi` | Удалить, основной браузер Zen. Данные тоже удалены | Готово 27.12.2026 |
| `chromium` | Удалить, его заменяет Helium из Nix. Ярлык GKFEED на ПК переведён на Helium. Данные тоже удалены | Готово 27.12.2026 |
| `firefox` `geckodriver` | Удалить вместе с данными, основной браузер Zen | Готово 27.12.2026 |
| `intellij-idea-oss` | Оставить в pacman: в Nix версия старее (2025.3.4), плагины закреплены для 2026.2 | Решено ранее, см. `nix/docs/idea-plugins.md` |
| `texlive-*` | Удалить, вместо LaTeX используется Typst из Nix | Готово 27.12.2026 |
| `zed` `helix` | Удалить с ПК, основной редактор Neovim. На ноутбуке Zed остаётся из Nix. Данные на ПК тоже удалены | Готово 27.12.2026 |
| `mariadb` `mysql-workbench` `pgcli` `php` | Удалить, не используются. Базы работают в Docker | Готово 27.12.2026 |
| `gleam` `r` `nasm` `musl` `raylib` `sfml` | Удалить, не используются. `zip` и `tk` остались | Готово 27.12.2026 |
| `ghc` | Удалить. Для Haskell запускать `nix shell nixpkgs#ghc` | Готово 27.12.2026 |
| `godot` `kodi` `audacity` | Удалить, не используются. Проекты остались | Готово 27.12.2026 |
| `blender` | Удалить | Готово 27.12.2026 |
| `gimp` `kdenlive` | Удалить, не используются. Файлы остались | Готово 27.12.2026 |
| `inkscape` | Удалить | Готово 27.12.2026 |
| `obs-studio` | Оставить в pacman: запись через NVENC работает, в Nix версия старее | Решено 27.12.2026 |
| `discord` `element-desktop` `obsidian` | Удалить. Discord заменил Legcord из Nix. `~/Notes` не тронута | Готово 27.12.2026 |
| Настройки и кэш удалённых программ в домашней папке | Удалить | Готово 27.12.2026 |
| `amberol` `audacious` `easytag` `gnome-music` `gst-libav` `gst-plugins-ugly` | Удалить, музыку открывает Gapless из Nix | Готово 27.12.2026 |
| `nushell` `aichat` `neomutt` `msmtp` `w3m` `figlet` `entr` `ttyd` `hping` `lsd` `duf` `pngquant` `tldr` `inxi` `dialog` `wgcf` `ueberzugpp` | Удалить, не используются | Готово 27.12.2026 |
| `watchexec` | Перенести в Nix: `make` в проектах GKBOT перезапускает через него бота | Готово 27.12.2026 |
| `ncdu` `lazydocker` `speedtest-cli` `shfmt` `tuicr` `pv` `onefetch` | Удалить, не используются | Готово 27.12.2026 |
| `ripgrep` `unzip` `zip` `7zip` `wget` `github-cli` `fzf` `gdu` `yt-dlp` `aria2` `rclone` `xh` `just` `gitleaks` `eza` `fastfetch` | Перенести в Nix для обеих машин. `7z` даёт `_7zz-rar`: `p7zip` не открывает RAR. `wget` остаётся и в pacman: от него зависит `lxc` | Готово 27.12.2026 |
| `podman` `virt-manager` | Удалить вместе с данными Podman. Контейнеры работают в Docker, машины в `~/vms` запускает quickemu | Готово 27.12.2026 |
| `virtualbox` `virtualbox-guest-iso` | Удалить вместе с настройками: файлов машин уже не было. Для машин есть quickemu | Готово 27.12.2026 |
| `qemu-full` | Заменить на `qemu-desktop` и `qemu-system-aarch64`: их использует quickemu | Готово 27.12.2026 |
| `gnome-calendar` `yaak` `freerdp` `tigervnc` `xorg-xinit` `rpi-imager` `imv`, FreeRDP из Flatpak | Удалить, не используются | Готово 27.12.2026 |
| Системный Flatpak: jamovi, вторая копия Chiaki, неиспользуемые среды | Удалить. Chiaki для PS5 остаётся в Flatpak пользователя | Готово 27.12.2026 |
| `papirus-icon-theme` `otf-latin-modern` `ttf-linux-libertine` | Удалить, не используются | Готово 27.12.2026 |
| `opendesktop-fonts` `otf-ipafont` `ttf-arphic-ukai` `ttf-hannom` `ttf-sazanami` `ttf-vlgothic` `wqy-bitmapfont` `wqy-microhei` `wqy-zenhei` | Заменить на Noto Sans CJK из Nix для обеих машин | Готово 27.12.2026 |
| `clang` `jupyterlab` `jupyter-notebook` `gradle` `yarn` `nvm` `python-pipx` `python-distutils-extra` `repo` | Удалить. Языки берутся из Nix, проекты запускают свой `gradlew`, Jupyter доступен через `uvx` | Готово 27.12.2026 |
| `xclip` `xsel` `hdparm` `evtest` `openbsd-netcat` `paprefs` `hyprlock` `ex-vi-compat` | Удалить, не используются | Готово 27.12.2026 |
| `stow` | Удалить: не запускался с марта 2025, скрипты его не используют | Готово 27.12.2026 |
| `zathura` `zathura-pdf-mupdf` `tesseract-data-*` `feh` | Перенести в Nix для обеих машин | Готово 27.12.2026 |
| `okular` `scrcpy` | Перенести в Nix только на ПК | Готово 27.12.2026 |
| `wireshark-qt` `whisper-cpp` `espeak-ng` | Удалить, не используются | Готово 27.12.2026 |
| `lan-mouse` `nmap` | Перенести в Nix для обеих машин. `lan-mouse` запускает виджет Quickshell | Готово 27.12.2026 |
| `gparted` | Оставить в pacman: работает с дисками от root | Решено 27.12.2026 |
| `neovim` | Удалить, `nvim` запускает сборку из репозитория. `vim` остаётся для системных файлов | Готово 27.12.2026 |
| `nautilus` | Перенести в Nix для обеих машин вместо Dolphin. `gvfs` на ПК остаётся в pacman | Готово 27.12.2026 |
| Зависимости, которые больше никому не нужны | Удалить 541 пакет, около 2,8 ГБ. Для программ вне pacman оставлены `libayatana-appindicator`, `libxml2-legacy`, `python-tomlkit`, `rpcbind`, `xorg-server-xvfb`, `xorg-xwininfo`, `inetutils`, `hyprland-qt-support`, `webp-pixbuf-loader`, `ttf-nerd-fonts-symbols`. `miniupnpc` возвращён для Chiaki с генерацией кадров | Готово 27.12.2026 |
| `pnpm` | Перенести в Nix для обеих машин | Готово 27.12.2026 |
| `android-udev` `libnotify` `udisks2` `upower` `gvfs` `qt6-webengine` `qt6-multimedia` | Оставить в pacman: нужны `scrcpy`, панели, Nautilus и Chiaki | Решено 27.12.2026 |
| `npm` `python-pip` `openresolv` `noise-suppression-for-voice` `xorg-xhost` `xterm` `python-pycryptodomex` `python-websockets` `python-socksio` `python-sniffio` | Удалить. Node.js и Python есть в Nix, DNS ведёт `systemd-resolved` | Готово 27.12.2026 |
| `bluetui` `pavucontrol` | Перенести в Nix для обеих машин | Готово 27.12.2026 |
| `pass` `pass-otp` | Перенести в Nix на ПК, на ноутбуке уже есть | Готово 27.12.2026 |

## Что осталось

Оставшиеся пакеты записаны в [scripts/arch-packages.txt](../scripts/arch-packages.txt).
`make check-packages` показывает разницу между списком и системой.
