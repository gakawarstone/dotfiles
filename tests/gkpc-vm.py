# ruff: noqa: F821
import json
import shlex


def user(command):
    """Run a fish command as gws, with access to the graphical session."""
    environment = (
        "set -x XDG_RUNTIME_DIR /run/user/1000; set -x WAYLAND_DISPLAY wayland-1;"
        "set -x HYPRLAND_INSTANCE_SIGNATURE (ls /run/user/1000/hypr 2>/dev/null | head -n 1);"
    )
    return "su -l gws -c " + shlex.quote(environment + command)


def clients():
    return json.loads(machine.succeed(user("hyprctl clients -j")))


failed = []


def check(command, name=None, timeout=60):
    """Record a failure and go on, so that one run shows all of them."""
    status, output = machine.execute(f"( {command} ) 2>&1", timeout=timeout)
    print(f"[{status}] {name or command}: {output.strip().splitlines()[:6]}")
    if status:
        failed.append(name or command)


def step(name):
    print(f"=== {name}")


machine.start()
machine.wait_for_unit("multi-user.target")

step("System services")
for unit in ("NetworkManager", "docker", "sshd", "cron", "greetd", "home-manager-gws"):
    machine.wait_for_unit(f"{unit}.service")
machine.wait_for_unit("user@1000.service")
print(machine.succeed("systemctl --failed --no-legend --plain"))

step("Secrets decrypted with the SSH host key")
machine.succeed(
    "grep -q test@example.org /home/gws/.gitconfig",
    "test $(stat -Lc %a:%U /home/gws/.wakatime.cfg) = 600:gws",
    "test -s /run/secrets/hsflensburg-gitlab",
)

step("Settings from Arch")
for command in (
    "grep -q 'chgrp wheel /sys%p/energy_uj' /etc/udev/rules.d/99-local.rules",
    "modprobe --showconfig | grep '^options nvidia.drm .*modeset=1'",
    # udev applies the settings when the interface appears, as on the PC.
    "modprobe dummy && ip link add eno1 type dummy && udevadm settle",
    "test $(cat /proc/sys/net/ipv4/conf/eno1/arp_ignore) = 1",
    "test $(cat /proc/sys/net/ipv4/conf/eno1/arp_announce) = 2",
    "docker network create test && docker network inspect test | grep -F '\"Subnet\": \"10.0.'",
    "grep -ix 'PasswordAuthentication no' /etc/ssh/sshd_config",
    "iptables -S nixos-fw | grep -e '-i eno1 .*--dport 53317'",
    "grep DisableAppUpdate /etc/zen/policies/policies.json",
    "getent hosts raspberry",
    "modinfo v4l2loopback nvidia-drm",
):
    check(command)

step("Waydroid")
# Android itself needs 2.3 GB of images. A network namespace takes its place,
# and another one is a server outside the PC.
check("! systemctl is-active waydroid-container", "Waydroid does not start at boot")
check(user("busctl --system introspect id.waydro.Container /ContainerManager") + " && systemctl is-active waydroid-container",
      "D-Bus starts Waydroid for gws")
check("mkdir /tmp/binder && mount -t binder binder /tmp/binder && test -c /tmp/binder/binder-control")
machine.succeed(
    "$(dirname $(readlink -f /run/current-system/sw/bin/waydroid))/data/scripts/waydroid-net.sh start >&2",
    "ip netns add android && ip link add veth-android type veth peer name eth0 netns android",
    "ip link set veth-android master waydroid0 up && ip -n android link set eth0 up",
    "ip netns add server && ip link add veth-server type veth peer name eth0 netns server",
    "ip addr add 172.31.0.1/24 dev veth-server && ip link set veth-server up",
    "ip -n server addr add 172.31.0.2/24 dev eth0 && ip -n server link set eth0 up",
    "ip -n server route add 192.168.240.0/24 via 172.31.0.1",
    "mkdir /tmp/empty",
)
for name in ("android", "server"):
    machine.succeed(f"systemd-run --unit http-{name} ip netns exec {name} /usr/bin/python3 -m http.server -d /tmp/empty 80")
lease = machine.succeed("ip netns exec android udhcpc -i eth0 -n -q -f -s /bin/true 2>&1")
print(lease)
address = lease.split("lease of ")[1].split()[0]
machine.succeed(
    f"ip -n android addr add {address}/24 dev eth0",
    "ip -n android route add default via 192.168.240.1",
)
curl = "curl -sS -o /dev/null --connect-timeout 2"
machine.wait_until_succeeds(f"{curl} http://172.31.0.2 && {curl} http://{address}", timeout=20)
for moment in ("before", "after"):
    if moment == "after":
        # The policy that Docker sets on Arch.
        machine.succeed("iptables -P FORWARD DROP", "systemctl restart docker")
    print(machine.succeed("iptables -S FORWARD; iptables -S DOCKER-USER"))
    check("test $(iptables -S DOCKER-USER | grep -c waydroid0) = 3", f"DOCKER-USER rules {moment} the restart of Docker")
    check(f"ip netns exec android {curl} http://172.31.0.2", f"Outgoing connection {moment}")
    check(f"! ip netns exec server {curl} http://{address}", f"No incoming connection {moment}")
check("ip netns exec android nslookup raspberry 192.168.240.1 | grep -F 192.168.178.90", "DNS for Android")

step("Programs")
commands = [
    "claude --version",
    "codex --version",
    "docker-compose version",
    "ddcutil --version",
    "gamescope --version",
    "git --version",
    "java --version",
    "nvim --headless +q",
    "obs --version",
    "python3 --version",
    "quickemu --version",
    "scrcpy --version",
    "sunshine --version",
    "thunderbird --version",
    "zen-browser --version",
    "/usr/bin/python3 --version",
    "chiaki-cli --help",
    "/bin/bash --version",
    "test -x /usr/bin/quickshell -a -x /usr/bin/notify-send -a -x /usr/bin/secret-tool",
    "type -p steam idea t3code webcam lock screen toggle_theme portproton ps5-pro ipad-screen",
]
# All at once: each one mostly waits for the disk.
jobs = " ".join(
    f"(timeout 60 {user(command)} > /tmp/check-{i} 2>&1; echo $? > /tmp/status-{i}) &"
    for i, command in enumerate(commands)
)
machine.succeed(f"{jobs} wait", timeout=90)
for i, command in enumerate(commands):
    check(f"cat /tmp/check-{i}; exit $(cat /tmp/status-{i})", command)

step("Login")
machine.wait_until_tty_matches("1", "Username|login")
machine.screenshot("1-login")
machine.send_chars("gws\n")
machine.wait_until_tty_matches("1", "Password")
machine.send_chars("test\n")
machine.wait_until_succeeds("pgrep -u gws -x '.?Hyprland.*'", timeout=60)
machine.wait_until_succeeds(user("hyprctl monitors -j | grep -q 1920"), timeout=60)
print(machine.succeed(user("hyprctl configerrors; hyprctl monitors")))

step("Desktop")
machine.wait_until_succeeds("pgrep -u gws -f quickshell", timeout=60)
# Legcord opens no window without a network.
expected = {"zen", "org.telegram.desktop", "io.github.billsecond.mailcraft", "herdr", "com.t3tools.T3Code"}
for _ in range(60):
    seen = {client["class"] for client in clients()}
    if expected <= seen:
        break
    machine.sleep(1)
print("Windows:", sorted((c["workspace"]["name"], c["class"], c["title"]) for c in clients()))
missing = expected - seen
machine.sleep(5)
for number in (1, 2, 3):
    machine.succeed(user(f"hyprctl dispatch 'hl.dsp.focus({{workspace = {number}}})'"))
    machine.sleep(3)
    machine.screenshot(f"2-workspace-{number}")

step("Chiaki")
# The launchers look for this window class, and close Chiaki before waking the PS5.
machine.succeed(user("systemd-run --user chiaki"))
machine.wait_until_succeeds(user("hyprctl clients | grep -E 'class: chiaki-ng$'"), timeout=30)
machine.screenshot("3-chiaki")
launcher = "import runpy; ps5 = runpy.run_path('/home/gws/dotfiles/bins/ps5-pro'); "
print(machine.succeed(user(f'python3 -c "{launcher}print(ps5[\'CHIAKI\'], ps5[\'CONFIG\'])"')))
def find(name):
    return user(f"hyprctl eval 'assert(hl.get_window(\"class:^({name}|io[.]github[.]streetpea[.]Chiaki4deck)$\"))' | grep -x ok")
machine.fail(find("no-such-window"))
machine.succeed(find("chiaki-ng"))
machine.succeed(user(f'python3 -c "{launcher}ps5[\'close_chiaki\']()"'))
machine.wait_until_fails(user("hyprctl clients | grep 'class: chiaki-ng'"), timeout=10)

step("Lock and unlock")
machine.succeed(user("lock >/dev/null 2>&1"))
print(machine.succeed("ps -u gws -o comm,args | grep -i swaylock"))
machine.succeed("pgrep -u gws -f '[s]waylock --daemonize'")
machine.sleep(2)
machine.screenshot("4-lock")
machine.send_chars("test\n")
machine.wait_until_fails("pgrep -u gws -f '[s]waylock --daemonize'", timeout=20)

step("State")
print(machine.succeed(user("systemctl --user --failed --no-legend --plain")))
print(machine.succeed("systemctl --failed --no-legend --plain"))
print(machine.succeed("journalctl -b -p err --no-pager | tail -n 40"))

assert not failed, f"Checks failed: {failed}"
assert not missing, f"Windows missing: {missing}"
