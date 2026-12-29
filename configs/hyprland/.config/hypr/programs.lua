return {
    terminal = "foot",
    file_manager = "nautilus",
    menu = "wofi --show run",
    lockscreen = "lock",
    screen = "screen area",
    -- Plain Hyprland before 0.57 does not start graphical-session.target.
    start_session_services = [[
        if ! (command -v uwsm >/dev/null && uwsm check is-active) &&
            systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE \
                XDG_SESSION_TYPE XCURSOR_SIZE EDITOR VISUAL; then
            for service in awatcher.service hypridle.service; do
                if systemctl --user --quiet is-enabled "$service"; then
                    systemctl --user restart "$service"
                fi
            done
        fi
    ]],
}
