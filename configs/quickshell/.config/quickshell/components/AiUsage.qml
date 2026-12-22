import QtQuick
import QtQuick.Layouts
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth + 22
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property alias menuOpen: popup.visible
    required property var codex
    required property var claude
    readonly property bool light: Theme.base.hslLightness > 0.5
    readonly property color codexAccent: light ? Theme.mauve : "#c4adff"
    readonly property color claudeAccent: light ? "#b5502f" : "#ec9576"
    readonly property string fontFamily: "MonaspiceKr Nerd Font"

    onClicked: menuOpen = !menuOpen

    component Value: Text {
        required property var snapshot
        text: snapshot.text || "--"
        font.bold: true
        font.pixelSize: 14
        font.family: root.fontFamily
    }

    Rectangle {
        anchors.centerIn: parent
        width: root.implicitWidth
        height: 28
        radius: height / 2
        color: Qt.alpha(Theme.overlay2, root.containsMouse || root.menuOpen ? 0.25 : 0.15)
    }

    RowLayout {
        id: layout
        anchors.centerIn: parent
        spacing: 5

        Text {
            text: root.codex.burn_time ? "󰈸" : "󰚩"
            font.pixelSize: 18
            color: codexValue.color
            font.family: root.fontFamily
        }

        Value {
            id: codexValue
            snapshot: root.codex
            color: !snapshot.ok ? Theme.overlay2 : snapshot.color === "peach" ? Theme.peach
                : snapshot.color === "luna" ? Theme.mauve : root.codexAccent
        }

        Rectangle {
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitWidth: 1
            implicitHeight: 14
            color: Theme.surface2
        }

        ClaudeMark {
            visible: !root.claude.burn_time
            size: 17
            color: claudeValue.color
        }

        Text {
            visible: !!root.claude.burn_time
            text: "󰈸"
            font.pixelSize: 18
            color: claudeValue.color
            font.family: root.fontFamily
        }

        Value {
            id: claudeValue
            snapshot: root.claude
            // Peach is too close to Claude's own accent to signal exhaustion.
            color: !snapshot.ok ? Theme.overlay2 : snapshot.color === "peach" ? Theme.red : root.claudeAccent
        }
    }

    AiUsagePopup {
        id: popup
        anchorItem: root
        codex: root.codex
        claude: root.claude
        codexAccent: root.codexAccent
        codexWeeklyAccent: root.light ? Theme.blue : "#a6c8ff"
        claudeAccent: root.claudeAccent
        claudeWeeklyAccent: root.light ? "#8f6350" : "#f2cbb8"
    }
}
