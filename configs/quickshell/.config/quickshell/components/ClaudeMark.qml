import QtQuick

Item {
    id: root
    property color color
    property int size: 16
    readonly property int rays: 11

    implicitWidth: size
    implicitHeight: size

    Repeater {
        model: root.rays
        Item {
            required property int index
            anchors.fill: parent
            rotation: index * 360 / root.rays
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.index % 2 ? 0 : root.size * 0.06
                width: root.size * 0.1
                height: root.size / 2 - y
                radius: width / 2
                color: root.color
                antialiasing: true
            }
        }
    }
}
