pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

Rectangle {
    id: root

    required property var messages
    required property int count
    required property bool expanded
    required property string timestamp
    required property bool hovered

    implicitHeight: Math.max(148, content.implicitHeight + 32)
    radius: 9
    color: hovered ? "#fff0d4" : "#f9e9c9"

    ClippingRectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 120
        topLeftRadius: root.radius
        bottomLeftRadius: root.radius
        color: "transparent"

        Image {
            source: "../artwork/notifications/zamay.png"
            width: 120
            height: 360
        }
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.leftMargin: 114
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.top: parent.top
        anchors.topMargin: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 20
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.maximumWidth: 170
                implicitHeight: 32
                rotation: -2.5
                color: "#c82f1a"
                antialiasing: true

                Text {
                    anchors.fill: parent
                    anchors.margins: 3
                    text: "МИР ТРУД ЗАМАЙ"
                    font.family: "Impact"
                    font.pixelSize: 21
                    fontSizeMode: Text.HorizontalFit
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: "#fff4d8"
                }
            }

            Item { Layout.fillWidth: true; Layout.maximumWidth: 10 }

            Text {
                text: root.timestamp
                font.family: "monospace"
                font.pixelSize: 13
                font.bold: true
                color: "#221c18"
            }
        }

        Repeater {
            model: root.messages

            delegate: ColumnLayout {
                id: message
                required property int index
                required property string modelData
                readonly property var parts: /^([^:\n]{1,64}):\s+([\s\S]+)$/.exec(modelData)
                readonly property string body: parts ? parts[2] : modelData
                readonly property bool voice: /^(voice message|голосовое сообщение)$/i.test(body.trim())
                readonly property var media: /^(photo|фото|video|видео)(?:,\s*([\s\S]*))?$/i.exec(body.trim())
                Layout.fillWidth: true
                spacing: 3

                Rectangle {
                    visible: message.index > 0
                    Layout.fillWidth: true
                    Layout.bottomMargin: 5
                    implicitHeight: 1
                    color: "#33221c18"
                }

                Text {
                    visible: text.length > 0
                    Layout.fillWidth: true
                    text: message.parts ? message.parts[1] : ""
                    textFormat: Text.PlainText
                    font.pixelSize: 15
                    font.bold: true
                    color: "#aa2716"
                    elide: Text.ElideRight
                }

                Image {
                    id: banner
                    readonly property var design: {
                        if (message.voice)
                            return { icon: "voice", label: "ГОЛОСОВОЕ", left: 49, size: 21, spacing: 0.55, color: "#fff4d8" }
                        if (message.media && /^(photo|фото)$/i.test(message.media[1]))
                            return { icon: "photo", label: "ФОТО", left: 83, size: 25, spacing: 1.8, color: "#c82f1a" }
                        return { icon: "video", label: "ВИДЕО", left: 100, size: 19, spacing: 1.6, color: "#fff4d8" }
                    }
                    visible: message.voice || message.media !== null
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    source: visible ? "../artwork/notifications/zamay-" + design.icon + ".svg" : ""

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: banner.design.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: banner.design.label
                        font.family: "Impact"
                        font.pixelSize: banner.design.size
                        font.letterSpacing: banner.design.spacing
                        rotation: -1
                        color: banner.design.color
                    }
                }

                Text {
                    visible: !message.voice && text.length > 0
                    Layout.fillWidth: true
                    text: message.media ? (message.media[2] || "") : message.body
                    textFormat: Text.PlainText
                    font.pixelSize: 15
                    color: "#221c18"
                    wrapMode: Text.Wrap
                    maximumLineCount: root.count > 1 && !root.expanded ? 2 : 4
                    elide: Text.ElideRight
                }
            }
        }
    }

    Rectangle {
        visible: root.count > 1
        x: 73
        y: 29
        implicitWidth: Math.max(24, number.implicitWidth + 12)
        implicitHeight: 24
        radius: 12
        color: "#221c18"
        border.color: "#f9e9c9"
        Text {
            id: number
            anchors.centerIn: parent
            text: root.count
            font.pixelSize: 14
            font.bold: true
            color: "#fff4d8"
        }
    }
}
