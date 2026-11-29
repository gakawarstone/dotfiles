import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    property int failedChecks: 0
    property bool outage: false
    property bool dismissed: false
    readonly property bool alertVisible: outage && !dismissed
    readonly property url guideUrl: Qt.resolvedUrl("fritzbox-diagnostics.html")

    function openGuide() {
        Qt.openUrlExternally(guideUrl)
    }

    function dismissAlert() {
        dismissed = true
    }

    function recordCheck(result) {
        if (result === "offline") {
            failedChecks = Math.min(failedChecks + 1, 3)
            if (failedChecks === 3) outage = true
        } else {
            failedChecks = 0
            if (result === "online" || result === "inactive") {
                outage = false
                dismissed = false
            }
        }
    }

    Process {
        id: connectivityCheck
        command: ["sh", Quickshell.shellPath("scripts/gknet-connectivity.sh")]
        stdout: StdioCollector { id: result }
        onExited: exitCode => root.recordCheck(exitCode === 0 ? result.text.trim() : "unknown")
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!connectivityCheck.running) connectivityCheck.running = true
        }
    }
}
