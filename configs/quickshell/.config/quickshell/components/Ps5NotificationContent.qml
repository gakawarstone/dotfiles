import QtQuick

Rectangle {
    id: root

    required property color accent
    required property string status
    required property string timestamp
    required property bool hovered

    implicitHeight: 66
    radius: 14
    color: hovered ? "#34354b" : "#2c2d41"

    Rectangle {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        radius: 12
        color: Qt.alpha(root.accent, 0.12)

        Ps5Mark {
            anchors.centerIn: parent
            width: 26
            height: 22
            accent: root.accent
        }
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Text {
            text: "PS5 Pro"
            color: "#dce1fa"
            font.pixelSize: 15
            font.bold: true
        }

        Row {
            spacing: 7

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 4
                color: root.status === "No reply" ? "transparent" : root.accent
                border.color: root.accent
            }

            Text {
                text: root.status
                textFormat: Text.PlainText
                color: root.accent
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    Text {
        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 37
        text: root.timestamp
        color: "#a2a9c5"
        font.pixelSize: 12
    }
}
