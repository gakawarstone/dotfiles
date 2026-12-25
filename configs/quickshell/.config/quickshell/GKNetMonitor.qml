import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick

Scope {
    id: root

    property int failedChecks: 0
    property bool outage: false
    property bool dismissed: false
    readonly property bool alertVisible: outage && !dismissed
    readonly property url guideUrl: Qt.resolvedUrl("fritzbox-diagnostics.html")

    // The Wi-Fi interface connected to GKNet, or empty.
    readonly property string device: Networking.devices.values.find(device =>
        device.type === DeviceType.Wifi
        && device.networks.values.some(network => network.connected && network.name === "GKNet"))?.name ?? ""

    onDeviceChanged: if (device === "") recordCheck("inactive")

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
        property string device: ""
        command: ["sh", Quickshell.shellPath("scripts/gknet-connectivity.sh"), device]
        stdout: StdioCollector { id: result }
        onExited: exitCode => {
            // The connection can change during a check. Its result then says nothing about GKNet.
            if (device === root.device)
                root.recordCheck(exitCode === 0 ? result.text.trim() : "unknown")
        }
    }

    Timer {
        interval: 15000
        running: root.device !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (connectivityCheck.running) return
            connectivityCheck.device = root.device
            connectivityCheck.running = true
        }
    }
}
