pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import ".."

PopupWindow {
    id: popup

    readonly property string popupFont: "MonaspiceKr Nerd Font"
    property var anchorItem
    property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    readonly property var devices: powered ? Bluetooth.devices.values : []
    property string preferredAddress: ""
    readonly property var primaryDevice: devices.find(device => device.connected && device.address === preferredAddress)
        ?? devices.find(device => device.connected) ?? null

    color: "transparent"
    implicitWidth: 346
    implicitHeight: column.implicitHeight + 10
    anchor.item: anchorItem
    anchor.rect.x: (anchorItem?.width ?? 0) - width
    anchor.rect.y: (anchorItem?.height ?? 0) + 5

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.color: Theme.surface0
        radius: 16

        Column {
            id: column
            x: 12
            width: parent.width - 24

            RowLayout {
                x: 5
                width: parent.width - 10
                height: 53
                spacing: 8

                Text {
                    text: "󰂯"
                    font.pixelSize: 21
                    color: Theme.mauve
                    font.family: popup.popupFont
                }

                Text {
                    Layout.fillWidth: true
                    text: "Bluetooth"
                    font.pixelSize: 16
                    font.bold: true
                    font.family: popup.popupFont
                    color: Theme.text
                }

                Rectangle {
                    implicitWidth: 36
                    implicitHeight: 20
                    radius: 10
                    color: popup.powered ? Theme.mauve : Theme.surface2

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.base
                        x: popup.powered ? 19 : 3
                        y: 3
                        Behavior on x { NumberAnimation { duration: 160 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !!popup.adapter
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: "Bluetooth"
                        Accessible.checked: popup.powered
                        Accessible.onPressAction: if (enabled) popup.adapter.enabled = !popup.powered
                        onClicked: popup.adapter.enabled = !popup.powered
                    }
                }
            }

            BluetoothDeviceButton {
                id: card
                device: popup.primaryDevice
                visible: !!device
                height: 93

                Rectangle {
                    width: parent.width
                    height: parent.height
                    radius: 11
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.tint(Theme.base, Qt.alpha(Theme.mauve, card.containsMouse ? 0.24 : 0.17)) }
                        GradientStop { position: 1; color: Qt.tint(Theme.base, Qt.alpha(Theme.mauve, 0.1)) }
                    }

                    Item {
                        anchors.right: parent.right
                        width: 122
                        height: parent.height
                        clip: true

                        Repeater {
                            model: 5
                            Rectangle {
                                required property int index
                                anchors.centerIn: parent
                                width: (index + 1) * 24
                                height: width
                                radius: width / 2
                                color: "transparent"
                                border.color: Theme.mauve
                                opacity: 0.16 - index * 0.03
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 100
                            height: 92
                            rotation: 12
                            antialiasing: true
                            fillMode: Image.PreserveAspectFit
                            sourceSize.width: 200
                            source: card.art && card.art !== "dualsense"
                                ? "../artwork/bluetooth/" + card.art + ".svg" : ""
                        }

                        DualSenseIcon {
                            anchors.centerIn: parent
                            visible: card.art === "dualsense"
                            scale: 3.6
                            rotation: 12
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !card.art
                            text: "󰂯"
                            font.pixelSize: 52
                            color: Theme.mauve
                            font.family: popup.popupFont
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 15
                        width: parent.width - 137
                        spacing: 5

                        RowLayout {
                            spacing: 7
                            Rectangle { implicitWidth: 6; implicitHeight: 6; radius: 3; color: Theme.green }
                            Text {
                                text: "Connected"
                                font.pixelSize: 12
                                color: Theme.mauve
                                font.family: popup.popupFont
                            }
                        }

                        Text {
                            width: parent.width
                            text: card.title
                            font.pixelSize: 17
                            font.bold: true
                            color: Qt.tint(Theme.text, Qt.alpha(Theme.mauve, 0.4))
                            font.family: popup.popupFont
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            visible: card.charge >= 0
                            spacing: 9

                            UsageBar {
                                implicitWidth: 70
                                implicitHeight: 5
                                value: Math.round(card.charge * 100)
                                fillColor: card.charge < 0.2 ? Theme.red : Theme.mauve
                            }

                            Text {
                                text: Math.round(card.charge * 100) + "%"
                                font.pixelSize: 12
                                font.family: popup.popupFont
                                color: Theme.text
                            }
                        }
                    }
                }
            }

            Item {
                visible: card.visible && popup.devices.length > 1
                width: 1
                height: 8
            }

            Repeater {
                model: popup.devices

                BluetoothDeviceButton {
                    id: row
                    required property var modelData
                    device: modelData
                    onConnectionRequested: address => popup.preferredAddress = address
                    visible: device.address !== popup.primaryDevice?.address
                    height: 35

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: row.containsMouse ? Theme.surface0 : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 19
                            horizontalAlignment: Text.AlignHCenter
                            text: row.glyph
                            font.pixelSize: 18
                            color: Theme.subtext0
                            font.family: popup.popupFont
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.title
                            font.family: popup.popupFont
                            font.pixelSize: 14
                            color: Theme.text
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: row.charge >= 0
                            text: Math.round(row.charge * 100) + "%"
                            font.pixelSize: 12
                            color: row.charge < 0.2 ? Theme.red : Theme.green
                            font.family: popup.popupFont
                        }

                        Text {
                            text: row.device.connected ? "󰄬" : "󰌹"
                            font.pixelSize: 17
                            color: row.device.connected ? Theme.green : row.containsMouse ? Theme.mauve : Theme.overlay1
                            font.family: popup.popupFont
                        }
                    }
                }
            }

            Text {
                visible: popup.devices.length === 0
                width: parent.width
                height: 42
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: !popup.adapter ? "Bluetooth unavailable" : popup.powered ? "No devices found" : "Bluetooth is off"
                color: Theme.subtext0
                font.pixelSize: 12
                font.family: popup.popupFont
            }
        }
    }
}
