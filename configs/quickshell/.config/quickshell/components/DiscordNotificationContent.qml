pragma ComponentBehavior: Bound
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property string summary
    required property string avatar
    required property var messages
    required property int count
    required property bool expanded
    required property string timestamp
    required property bool hovered

    // Legcord sends "Sender (#channel, Server)" for channels and just the sender for DMs.
    readonly property var parts: /^(.+)\s+\((#[^,]+?)(?:,\s*.+)?\)$/.exec(summary.trim())
    readonly property string sender: parts ? parts[1] : summary || "Discord"

    implicitHeight: Math.max(72, content.implicitHeight + 30)
    color: hovered ? "#333441" : "#2c2d39"
    border.color: "#494b59"
    radius: 17

    ClippingRectangle {
        id: portrait
        x: 15
        y: 15
        width: 38
        height: 38
        radius: 19
        color: "#434662"

        Image {
            id: image
            anchors.fill: parent
            source: root.avatar
            fillMode: Image.PreserveAspectCrop
            mipmap: true
        }

        Text {
            visible: image.status !== Image.Ready
            anchors.centerIn: parent
            text: Array.from(root.sender)[0].toUpperCase()
            textFormat: Text.PlainText
            color: "#e6e7ff"
            font.pixelSize: 17
            font.bold: true
        }
    }

    Rectangle {
        anchors.right: portrait.right
        anchors.bottom: portrait.bottom
        anchors.margins: -5
        width: 23
        height: 23
        radius: 12
        border.width: 2
        border.color: root.color
        color: "#5865f2"

        Text {
            anchors.centerIn: parent
            text: "\uf1ff"
            font.family: "MonaspiceKr Nerd Font"
            font.pixelSize: 14
            color: "white"
        }
    }

    ColumnLayout {
        id: content
        anchors.left: portrait.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 15
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 23
            spacing: 8

            Row {
                id: header
                Layout.fillWidth: true
                spacing: 8

                Text {
                    id: name
                    width: Math.min(implicitWidth, header.width * (channel.visible ? 0.55 : 1))
                    text: root.sender
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 16
                    font.bold: true
                    color: "white"
                }

                Rectangle {
                    id: channel
                    visible: !!root.parts
                    width: Math.min(label.implicitWidth + 12, header.width - name.width - header.spacing)
                    implicitHeight: 21
                    radius: 5
                    color: "#434662"

                    Text {
                        id: label
                        anchors.centerIn: parent
                        width: parent.width - 12
                        text: root.parts ? root.parts[2] : ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 13
                        color: "#c3c9ff"
                    }
                }
            }

            Text {
                text: (root.count > 3 && !root.expanded ? "× " + root.count + "   " : "") + root.timestamp
                color: "#b8bacc"
                font.pixelSize: 12
            }
        }

        Repeater {
            model: root.messages
            delegate: ColumnLayout {
                id: message
                required property int index
                required property string modelData
                Layout.fillWidth: true
                visible: modelData.length > 0
                spacing: 7

                Rectangle {
                    visible: message.index > 0
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: "#454653"
                }

                Text {
                    Layout.fillWidth: true
                    text: message.modelData
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: "#e6e7ef"
                    font.pixelSize: 14
                }
            }
        }
    }
}
