import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root

    required property var notificationCenter
    property var screen

    Component.onCompleted: notificationCenter.registerAnchor(root, screen)

    Layout.fillHeight: true
    implicitWidth: bell.implicitWidth + Math.ceil(badge.width / 2)

    Text {
        id: bell
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: "󰂚"
        color: Theme.text
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 18
    }

    Rectangle {
        id: badge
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
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.notificationCenter.toggle(root, root.screen)
    }
}
