import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth + 18
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property bool menuOpen: false
    property string usage: "--"
    property string detail: "No Codex usage snapshot"
    property bool available: false
    property string statusColor: "muted"
    readonly property bool exhausted: statusColor === "peach"
    readonly property color lavender: "#c4adff"
    readonly property color accent: !available ? Theme.overlay2 : exhausted ? Theme.peach : statusColor === "luna" ? Theme.mauve : lavender
    property bool burnTime: false
    property int primaryTarget: -1
    property int primaryLeft: 0
    property int secondaryTarget: -1
    property int secondaryLeft: 0
    property string primaryReset: "?"
    property string secondaryReset: "?"
    property bool reserveAvailable: false
    property bool reserveAllowed: false
    property int reserveUsed: 0
    property int reserveLeft: 0
    property string reserveReset: "?"
    property bool reserveLimitReached: false

    function markUnavailable(message) {
        available = false
        usage = "--"
        detail = message
        statusColor = "muted"
        burnTime = false
        primaryTarget = -1
        primaryLeft = 0
        secondaryTarget = -1
        secondaryLeft = 0
        primaryReset = "?"
        secondaryReset = "?"
        reserveAvailable = false
        reserveAllowed = false
        reserveUsed = 0
        reserveLeft = 0
        reserveReset = "?"
        reserveLimitReached = false
    }

    function handleResult(exitCode, output) {
        if (exitCode !== 0) {
            root.markUnavailable("Codex usage unavailable")
            return
        }

        try {
            const data = JSON.parse(output.trim())
            if (data.ok === false) {
                root.markUnavailable("Codex usage unavailable")
                return
            }

            root.usage = data.text || "--"
            root.detail = data.detail || "No Codex usage snapshot"
            root.statusColor = data.color || "muted"
            root.burnTime = data.burn_time === true
            root.primaryTarget = data.primary_target ?? -1
            root.primaryLeft = data.primary || 0
            root.secondaryTarget = data.secondary_target ?? -1
            root.secondaryLeft = data.secondary || 0
            root.primaryReset = data.primary_reset || "?"
            root.secondaryReset = data.secondary_reset || "?"
            root.reserveAvailable = data.reserve_available === true
            root.reserveAllowed = data.reserve_allowed === true
            root.reserveUsed = data.reserve_used || 0
            root.reserveLeft = data.reserve || 0
            root.reserveReset = data.reserve_reset || "?"
            root.reserveLimitReached = data.reserve_limit_reached === true
            root.available = true
        } catch (error) {
            root.markUnavailable("Codex usage parse failed")
        }
    }

    Process {
        id: codexUsage
        command: ["sh", "-c", "python3 \"$HOME/.config/quickshell/scripts/codex-usage.py\""]
        running: true
        stdout: StdioCollector {
            id: codexCollector
        }
        onExited: (exitCode) => root.handleResult(exitCode, codexCollector.text)
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: codexUsage.running = true
    }

    onClicked: menuOpen = !menuOpen

    Rectangle {
        anchors.centerIn: parent
        width: root.implicitWidth
        height: 28
        radius: height / 2
        color: Qt.alpha(root.accent, root.containsMouse || root.menuOpen ? 0.23 : 0.15)
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 5

        Text {
            text: root.burnTime ? "󰈸" : "󰚩"
            font.pixelSize: 18
            color: root.accent
            font.family: "MonaspiceKr Nerd Font"
        }

        Text {
            text: root.usage
            color: root.accent
            font.bold: true
            font.pixelSize: 14
            font.family: "MonaspiceKr Nerd Font"
        }
    }

    CodexUsagePopup {
        visible: root.menuOpen
        anchorItem: root
        available: root.available
        detail: root.detail
        primaryAccent: root.lavender
        primaryTarget: root.primaryTarget
        primaryLeft: root.primaryLeft
        secondaryTarget: root.secondaryTarget
        secondaryLeft: root.secondaryLeft
        primaryReset: root.primaryReset
        secondaryReset: root.secondaryReset
        reserveAvailable: root.reserveAvailable
        reserveAllowed: root.reserveAllowed
        reserveUsed: root.reserveUsed
        reserveLeft: root.reserveLeft
        reserveReset: root.reserveReset
        reserveLimitReached: root.reserveLimitReached

        onVisibleChanged: {
            if (!visible) root.menuOpen = false
        }
    }
}
