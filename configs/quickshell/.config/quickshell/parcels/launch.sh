#!/bin/sh

set -eu

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] &&
    hyprctl eval '
        local window = hl.get_window("title:^Parcel Tracker$")
        if not window or not window.mapped or window.class ~= "org.quickshell" then
            error("Parcel tracker window is closed")
        end
        hl.dispatch(hl.dsp.focus({ window = window }))
    ' >/dev/null 2>&1
then
    exit 0
fi

exec qs -d -n -p "$(dirname -- "$0")/shell.qml"
