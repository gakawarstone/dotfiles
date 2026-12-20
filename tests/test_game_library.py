"""Check the generated Home Manager catalogue without launching any games."""

import json
from pathlib import Path
import runpy
import sys
import tempfile


def check_catalogue(path):
    library = runpy.run_path("configs/quickshell/.config/quickshell/scripts/game-library.py")["game_library"]
    catalogue = json.loads(path.read_text())
    assert len({game["id"] for game in catalogue}) == len(catalogue)
    assert len({game["desktopId"] for game in catalogue}) == len(catalogue)
    entries = {game["id"]: game for game in catalogue}
    steam = entries["steam:1174180"]
    client = ["flatpak", "run", "com.valvesoftware.Steam", "-silent", "steam://rungameid/1174180"]
    installed = [
        {"id": steam["id"], "command": client, "cover": "cached", "lastPlayed": 42},
        {"id": "steam:999", "command": ["steam"]},
    ]

    with tempfile.TemporaryDirectory() as temp:
        config = Path(temp) / "games.json"
        assert library(config, installed)["games"] == installed
        gta = entries["GTA3"]
        exe = Path(temp) / "GTA III.exe"
        gta["portProton"] = str(exe)
        gta["cover"] = str(exe.with_suffix(".jpg"))
        config.write_text(json.dumps([gta, steam]))
        assert library(config, []) == {"games": [], "desktopIds": ["GTA3", steam["desktopId"]]}
        exe.touch()
        exe.with_suffix(".jpg").touch()
        games = library(config, installed)["games"]
        assert len(games) == 3
        rdr, other, local = games
        assert rdr["command"] == steam["command"] + client
        assert rdr["cover"] == "cached" and rdr["lastPlayed"] == 42
        assert other == installed[1]
        assert local["cover"] == exe.with_suffix(".jpg").as_uri()
        assert local["command"] == gta["command"]


if __name__ == "__main__":
    check_catalogue(Path(sys.argv[1]))
