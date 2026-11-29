#!/bin/sh

export LC_ALL=C

gknet_device() {
    wifi=$(nmcli -w 5 -t -e no -f ACTIVE,SSID,DEVICE device wifi list --rescan no) || return 1
    printf '%s\n' "$wifi" | sed -n 's/^yes:GKNet://p' | head -n 1
}

device=$(gknet_device) || exit 1
if [ -z "$device" ]; then
    printf '%s\n' inactive
    exit 0
fi

# Refresh NetworkManager's checks, then read GKNet's interface rather than the
# host-wide result, which may be full because another interface is online.
nmcli -w 30 networking connectivity check >/dev/null || exit 1
current_device=$(gknet_device) || exit 1
if [ "$current_device" != "$device" ]; then
    printf '%s\n' inactive
    exit 0
fi

states=$(nmcli -w 5 -g GENERAL.IP4-CONNECTIVITY,GENERAL.IP6-CONNECTIVITY device show "$device") || exit 1
printf '%s\n' "$states" | awk '
    $1 == 4 { online = 1 }
    $1 ~ /^[123]$/ { failed++ }
    END {
        if (online) print "online"
        else if (failed == 2) print "offline"
        else print "unknown"
    }
'
