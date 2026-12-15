pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property var messages
    required property int count
    required property bool expanded
    required property string timestamp
    required property bool hovered

    implicitHeight: Math.max(count > 1 ? 156 : 104, content.implicitHeight + 34)
    radius: 19
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: root.hovered ? "#e5eeff" : "#d9e7ff" }
        GradientStop { position: 1; color: root.hovered ? "#bfd3ff" : "#acc3ff" }
    }

    Image {
        id: robot
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: root.count > 1 ? 124 : 76
        height: width * 104 / 124
        source: "../artwork/notifications/gkbot.svg"
        sourceSize: Qt.size(width, height)
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 42
            Layout.bottomMargin: 5
            spacing: 8

            Text {
                text: "GKBOT"
                font.pixelSize: 17
                font.bold: true
                color: "#152849"
            }

            Rectangle {
                visible: root.count > 1
                implicitWidth: number.implicitWidth + 14
                implicitHeight: 21
                radius: 11
                color: "#3857af"

                Text {
                    id: number
                    anchors.centerIn: parent
                    text: "× " + root.count
                    font.pixelSize: 12
                    font.bold: true
                    color: "white"
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.timestamp
                font.pixelSize: 13
                color: "#43577e"
            }
        }

        Repeater {
            model: root.messages

            delegate: RowLayout {
                id: message
                required property string modelData
                readonly property var media: /^(photo|фото|video|видео),\s*(\S[\s\S]*)$/i.exec(modelData.trim())
                readonly property string caption: media ? media[2] : modelData.trim()
                readonly property bool started: /^(?:🔥\uFE0F?\s*)?матч начался$/i.test(caption)
                readonly property string icon: started ? "fire" : !media ? ""
                    : /^(video|видео)$/i.test(media[1]) ? "video" : "photo"

                visible: caption.length > 0
                Layout.fillWidth: true
                Layout.rightMargin: robot.width + 4
                Layout.bottomMargin: started ? 5 : 0
                spacing: 8

                Image {
                    visible: message.icon !== ""
                    source: visible ? "../artwork/notifications/" + message.icon + ".svg" : ""
                    sourceSize: Qt.size(message.started ? 23 : 18, message.started ? 23 : 18)
                }

                Text {
                    Layout.fillWidth: true
                    text: message.started ? "Матч начался" : message.caption
                    textFormat: Text.PlainText
                    font.pixelSize: message.started ? 21 : 15
                    font.bold: message.started
                    color: "#152849"
                    wrapMode: Text.Wrap
                    maximumLineCount: root.count > 1 && !root.expanded ? 2 : 4
                    elide: Text.ElideRight
                }
            }
        }
    }
}
