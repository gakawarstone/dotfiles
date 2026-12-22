import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import ".."

MouseArea {
    id: root

    required property PwNode node
    required property AudioPopup popup
    required property string label
    required property string icon
    property string barIcon: icon
    required property color accentColor
    property color mutedIconColor: Theme.red
    readonly property real volume: node?.audio?.volume ?? 0
    readonly property bool muted: node?.audio?.muted ?? false

    PwObjectTracker { objects: root.node ? [root.node] : [] }

    Layout.fillHeight: true
    implicitWidth: iconText.implicitWidth
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
        const reopen = !popup.visible || popup.anchorItem !== root;
        popup.visible = false;
        popup.anchorItem = root;
        popup.visible = reopen;
    }

    Connections {
        target: root.node?.audio ?? null
        enabled: !root.popup.visible && (root.node?.ready ?? false)
        function onVolumesChanged() { toast.trigger(); }
        function onMutedChanged() { toast.trigger(); }
    }

    Text {
        id: iconText
        anchors.centerIn: parent
        text: root.barIcon
        color: root.muted ? root.mutedIconColor : root.accentColor
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 18
    }

    StatusToast {
        id: toast
        namespace: root.label.toLowerCase() + "-toast"
        label: root.label
        icon: root.icon
        accentColor: root.accentColor
        iconColor: root.muted ? root.mutedIconColor : root.accentColor
        barColor: root.muted ? Theme.overlay0 : root.accentColor
        value: root.volume
    }
}
