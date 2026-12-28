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
