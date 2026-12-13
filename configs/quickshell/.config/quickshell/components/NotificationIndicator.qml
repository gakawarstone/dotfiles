import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root

    required property var notificationCenter
    property var screen

    Component.onCompleted: notificationCenter.registerAnchor(root, screen)

    Layout.fillHeight: true
    implicitWidth: bell.implicitWidth

    Text {
        id: bell
        anchors.centerIn: parent
        text: "󰂚"
        color: Theme.text
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 18
    }

    Rectangle {
        id: badge
        visible: root.notificationCenter.historyCount > 0
        anchors.horizontalCenter: bell.right
        anchors.top: parent.top
        anchors.topMargin: 2
        width: Math.max(height, count.implicitWidth + 6)
        height: 15
        radius: height / 2
        color: Theme.mauve
        border.color: Theme.base

        Text {
            id: count
            anchors.centerIn: parent
            text: root.notificationCenter.historyCount
            font.pixelSize: 10
            font.bold: true
            color: Theme.base
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.leftMargin: -5
        anchors.rightMargin: badge.visible ? -badge.width / 2 : -5
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.notificationCenter.toggle(root, root.screen)
    }
}
