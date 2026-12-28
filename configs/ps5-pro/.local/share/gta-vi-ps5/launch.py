# /// script
# dependencies = ["PSNAWP==3.0.3"]
# ///
"""Launch a game on the paired PS5 Pro and connect with Chiaki-ng."""

import argparse
import fcntl
from functools import partial
import os
from pathlib import Path
import shutil
import subprocess
import sys

from cloud import CloudAuthorizationError, CloudError, SonyConsoleService
from psnawp_api import PSNAWP

GAMES = {
    "gta-vi": ("GTA VI", "PPSA01547", "gws"),
    "fc-27": ("EA SPORTS FC 27", "PPSA34015", "gws"),
    "god-of-war-ragnarok": ("God of War Ragnarök", "PPSA08330", "gws"),
    "astros-playroom": ("Astro's Playroom", "PPSA01325", "gws"),
}
CONSOLE = "PS5-035"
HOST = "192.168.178.60"
FLATPAK = "/usr/bin/flatpak"
APP = "io.github.streetpea.Chiaki4deck"
# NixOS has Chiaki from nixpkgs. On Arch it is a Flatpak.
NATIVE = shutil.which("chiaki")
CHIAKI = [NATIVE] if NATIVE else [FLATPAK, "run", "--user", "--branch=master", APP]


def show_status(game, desktop_id, stage, message, *, progress_instance=None, progress_target="ps5-launch"):
    print(message, file=sys.stderr, flush=True)
    target = ["--id", progress_instance] if progress_instance else ["--config", "default"]
    try:
        result = subprocess.run(
            [
                "/usr/bin/quickshell", "ipc", *target, "call", progress_target, "gameStatus",
                game, desktop_id, stage, message,
            ],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
        if result.returncode != 0:
            print("Quickshell launch window unavailable.", file=sys.stderr)
    except (OSError, subprocess.TimeoutExpired):
        print("Quickshell launch window unavailable.", file=sys.stderr)


def launch(game, title_id, profile, report):
    if not os.access(CHIAKI[0], os.X_OK):
        report("error", "Chiaki не установлен.")
        return 1

    token = subprocess.run(
        ["/usr/bin/secret-tool", "lookup", "application", "gta-vi-ps5", "credential", "npsso"],
        capture_output=True,
        text=True,
        timeout=20,
    ).stdout.strip()
    if not token:
        report("error", "Разблокируй связку ключей или обнови авторизацию PSN.")
        return 1

    sony = SonyConsoleService(PSNAWP(token).authenticator)
    consoles = sony.consoles(include_inventory=True)
    matches = [
        console for console in consoles
        if ((console.get("device") or {}).get("name") or "").casefold() == CONSOLE.casefold()
    ]
    if len(matches) != 1:
        report("error", "PSN не смогла однозначно найти зарегистрированную PS5 Pro.")
        return 1

    console = matches[0]
    inventory = (console.get("systemData") or {}).get("installedTitles") or {}
    titles = inventory.get("titles")
    if titles is not None and not any(
        str(row.get("npTitleId", "")).upper().removesuffix("_00") == title_id
        for row in titles
    ):
        report("error", f"Установите {game} на PS5 Pro и попробуйте снова.")
        return 1

    sony.launch(
        title_id,
        console["duid"],
        timeout=65,
        on_accepted=lambda: report(
            "waiting", "Ждём, пока PS5 Pro запустит игру…"
        ),
    )
    report("connecting", "Подключаемся к PS5 Pro. Ждём видео с консоли…")
    print(f"PSN confirmed {game} launch. Opening Chiaki-ng with profile {profile or 'Default'}.", flush=True)
    result = subprocess.run(
        [
            *CHIAKI,
            f"--profile={profile}",
            "--fullscreen",
            "--exit-app-on-stream-exit",
            "stream", CONSOLE, HOST,
        ],
        check=False,
    )
    if result.returncode != 0:
        report("error", "Не удалось запустить видеотрансляцию с PS5 Pro.")
    return result.returncode


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", nargs="?", choices=GAMES, default="gta-vi")
    parser.add_argument("--progress-instance", help="Quickshell instance for launch progress")
    parser.add_argument("--progress-target", choices=("ps5-launch", "game-menu-ps5"), default="ps5-launch")
    args = parser.parse_args()
    game_key = args.game
    game, title_id, profile = GAMES[game_key]
    report = partial(
        show_status, game, f"{game_key}-ps5",
        progress_instance=args.progress_instance, progress_target=args.progress_target,
    )
    runtime_dir = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
    with (runtime_dir / "gta-vi-ps5.lock").open("w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            report("busy", "Игра на PS5 Pro уже запускается или открыта.")
            return 1
        try:
            report("checking", "Проверяю авторизацию и установленную игру.")
            return launch(game, title_id, profile, report)
        except CloudAuthorizationError:
            report("error", "Войдите заново в PlayStation Network для запуска игр с ярлыков.")
        except CloudError as exc:
            report("error", f"Не удалось подтвердить запуск игры «{game}».")
            print(exc, file=sys.stderr, flush=True)
        except Exception as exc:
            report("error", f"Не удалось запустить {game}. {type(exc).__name__}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
