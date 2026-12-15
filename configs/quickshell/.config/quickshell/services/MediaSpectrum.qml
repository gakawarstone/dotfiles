import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Scope {
    id: root
    required property bool active
    property var levels: [0, 0, 0, 0, 0]

    // The audio monitor captures the whole output, independently of the player
    // selected in each panel's popup.
    Process {
        command: ["python3", Quickshell.shellPath("scripts/media-spectrum.py")]
        running: root.active && Mpris.players.values.some(player => player.isPlaying)
        stdout: SplitParser {
            onRead: data => {
                const values = data.split(",").map(Number)
                if (values.length === 5 && values.every(Number.isFinite)) root.levels = values
            }
        }
        onRunningChanged: if (!running) root.levels = [0, 0, 0, 0, 0]
    }
}
