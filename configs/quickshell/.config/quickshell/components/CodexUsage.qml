import Quickshell
import QtQuick
import QtQuick.Layouts
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth + 18
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property bool menuOpen: false
    required property var snapshot
    readonly property bool exhausted: snapshot.color === "peach"
    readonly property color lavender: "#c4adff"
    readonly property color accent: !snapshot.ok ? Theme.overlay2 : exhausted ? Theme.peach : snapshot.color === "luna" ? Theme.mauve : lavender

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
            text: root.snapshot.burn_time ? "󰈸" : "󰚩"
            font.pixelSize: 18
            color: root.accent
            font.family: "MonaspiceKr Nerd Font"
        }

        Text {
            text: root.snapshot.text || "--"
            color: root.accent
            font.bold: true
            font.pixelSize: 14
            font.family: "MonaspiceKr Nerd Font"
        }
    }

    CodexUsagePopup {
        visible: root.menuOpen
        anchorItem: root
        available: !!root.snapshot.ok
        detail: root.snapshot.detail || "No Codex usage snapshot"
        primaryAccent: root.lavender
        primaryTarget: root.snapshot.primary_target ?? -1
        primaryLeft: root.snapshot.primary ?? 0
        secondaryTarget: root.snapshot.secondary_target ?? -1
        secondaryLeft: root.snapshot.secondary ?? 0
        primaryReset: root.snapshot.primary_reset || "?"
        secondaryReset: root.snapshot.secondary_reset || "?"
        reserveAvailable: !!root.snapshot.reserve_available
        reserveAllowed: !!root.snapshot.reserve_allowed
        reserveUsed: root.snapshot.reserve_used ?? 0
        reserveLeft: root.snapshot.reserve ?? 0
        reserveReset: root.snapshot.reserve_reset || "?"
        reserveLimitReached: !!root.snapshot.reserve_limit_reached

        onVisibleChanged: {
            if (!visible) root.menuOpen = false
        }
    }
}
