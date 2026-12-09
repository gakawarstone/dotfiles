return {
    terminal = "foot",
    file_manager = "dolphin",
    menu = "wofi --show run",
    lockscreen = "swaylock --daemonize --color 1e1e2e",
    screen = "screen area",
    -- Plain Hyprland does not start graphical-session.target.
    start_activity_watcher = [[
        if systemctl --user --quiet is-enabled awatcher.service &&
            ! (command -v uwsm >/dev/null && uwsm check is-active); then
            systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE &&
                systemctl --user restart awatcher.service
        fi
    ]],
}
