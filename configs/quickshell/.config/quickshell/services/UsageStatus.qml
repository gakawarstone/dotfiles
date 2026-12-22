import Quickshell
import Quickshell.Io
import QtQuick

// One poller per provider for the session, regardless of how many panels are visible.
Scope {
    id: root
    required property bool active
    required property string name
    required property string script
    property int interval: 60000
    property var snapshot: ({})

    Process {
        id: poll
        command: ["python3", "-B", Quickshell.shellPath(root.script)]
        stdout: StdioCollector { id: output }
        onExited: exitCode => {
            try {
                const data = exitCode === 0 ? JSON.parse(output.text) : null
                root.snapshot = data?.ok ? data : { detail: data?.detail || root.name + " usage unavailable" }
            } catch (error) {
                root.snapshot = { detail: root.name + " usage parse failed" }
            }
        }
    }

    Timer {
        interval: root.interval
        triggeredOnStart: true
        running: root.active
        repeat: true
        onTriggered: if (!poll.running) poll.running = true
    }
}
