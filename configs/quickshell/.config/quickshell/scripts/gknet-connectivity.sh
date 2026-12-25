#!/bin/sh
# Print whether the network interface $1 is online, offline or unknown.

export LC_ALL=C

device=$1

# Refresh NetworkManager's checks, then read this interface rather than the
# host-wide result, which may be full because another interface is online.
nmcli -w 30 networking connectivity check >/dev/null || exit 1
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
