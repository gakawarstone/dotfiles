"""Read PS5 power state over the local network."""

import json
import os
import socket
import subprocess


def wifi_route(host):
    # Only retry on Wi-Fi if it has a directly connected route to the console.
    try:
        routes = subprocess.check_output(
            ["ip", "-j", "-4", "route", "show", "match", host, "scope", "link"],
            stderr=subprocess.DEVNULL, timeout=1,
        )
        for route in json.loads(routes):
            device = route.get("dev")
            if device and os.path.isdir(f"/sys/class/net/{device}/wireless"):
                return device
    except (OSError, subprocess.SubprocessError, ValueError):
        pass
    return None


def probe_status(host, device=None):
    # An ephemeral port leaves Chiaki's wake port free.
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
            probe.settimeout(1)
            if device:
                probe.setsockopt(socket.SOL_SOCKET, socket.SO_BINDTODEVICE, device.encode())
            probe.connect((host, 9302))
            probe.send(b"SRCH * HTTP/1.1\ndevice-discovery-protocol-version:00030010\n\0")
            reply = probe.recv(4096).split(maxsplit=2)
    except OSError:
        return "unreachable"

    if len(reply) >= 2 and reply[0] == b"HTTP/1.1":
        return {b"200": "ready", b"620": "standby"}.get(reply[1], "unreachable")
    return "unreachable"


def poll_status(host):
    try:
        address = socket.gethostbyname(host)
    except OSError:
        return "unreachable"
    status = probe_status(address)
    if status == "unreachable":
        device = wifi_route(address)
        if device:
            return probe_status(address, device)
    return status


if __name__ == "__main__":
    print(poll_status(os.environ.get("PS5_PRO_HOST", "192.168.178.60")))
