import Quickshell
import Quickshell.Io
import QtQuick

// One poller for the session, regardless of how many panels are visible.
Scope {
    id: root
    required property bool active
    property var snapshot: ({})

    Process {
        id: poll
        command: ["python3", Quickshell.shellPath("scripts/codex-usage.py")]
        stdout: StdioCollector { id: output }
        onExited: exitCode => {
            try {
                const data = exitCode === 0 ? JSON.parse(output.text) : null
                root.snapshot = data?.ok ? data : { detail: "Codex usage unavailable" }
            } catch (error) {
                root.snapshot = { detail: "Codex usage parse failed" }
            }
        }
    }

    Timer {
        interval: 60000
        triggeredOnStart: true
        running: root.active
        repeat: true
        onTriggered: if (!poll.running) poll.running = true
    }
}
