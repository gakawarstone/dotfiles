pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "."

MouseArea {
    id: root

    readonly property bool failed: !IpadScreenStatus.busy
        && (IpadScreenStatus.error !== "" || IpadScreenStatus.screen !== null && !IpadScreenStatus.streaming)
    readonly property string statusText: IpadScreenStatus.busy
        ? (IpadScreenStatus.turningOn ? "Включается…" : "Выключается…")
        : IpadScreenStatus.error ? IpadScreenStatus.error
        : failed ? "Sunshine не запущен"
        : IpadScreenStatus.on ? "Включён" : "Выключен"

    Layout.fillHeight: true
    implicitWidth: icon.implicitWidth
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: popup.visible = !popup.visible
    onVisibleChanged: if (!visible) popup.visible = false

    Accessible.role: Accessible.Button
    Accessible.name: "Экран iPad · " + statusText
    Accessible.onPressAction: popup.visible = !popup.visible

    Text {
        id: icon
        anchors.centerIn: parent
        text: "󰓷"
        color: root.failed ? Theme.red : IpadScreenStatus.busy ? Theme.yellow
            : IpadScreenStatus.on ? Theme.green : Theme.overlay1
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 18
    }

    Timer {
        interval: 3000
        running: popup.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: IpadScreenStatus.refresh()
    }

    BarPopup {
        id: popup
        anchorItem: root
        onVisibleChanged: if (!visible) IpadScreenStatus.error = ""
        implicitWidth: 480
        implicitHeight: column.implicitHeight + 32

        Rectangle {
            anchors.fill: parent
            color: Theme.base
            border.color: Theme.surface1
            radius: 16

            ColumnLayout {
                id: column
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 12

                RowLayout {
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Экран iPad"
                            color: Theme.text
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.statusText
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            color: root.failed ? Theme.red : Theme.subtext0
                            font.pixelSize: 13
                        }
                    }

                    Controls.Switch {
                        id: toggle
                        padding: 0
                        enabled: !IpadScreenStatus.busy
                        opacity: enabled ? 1 : 0.5
                        // The state follows the real screen, not the click.
                        checkable: false
                        readonly property bool on: IpadScreenStatus.busy
                            ? IpadScreenStatus.turningOn : IpadScreenStatus.on
                        onClicked: IpadScreenStatus.toggle()
                        Accessible.name: "Экран iPad"
                        Accessible.checked: on

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        indicator: Rectangle {
                            implicitWidth: 44
                            implicitHeight: 24
                            radius: height / 2
                            color: toggle.on ? Theme.green : Theme.surface1

                            Rectangle {
                                x: toggle.on ? parent.width - width - 3 : 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 9
                                color: toggle.on ? Theme.base : Theme.text
                                Behavior on x { NumberAnimation { duration: 120 } }
                            }
                        }
                    }
                }

                ClippingRectangle {
                    Layout.fillWidth: true
                    // The iPad Air 11-inch panel is 2360x1640.
                    Layout.preferredHeight: Math.round(width * 1640 / 2360)
                    radius: 10
                    color: Theme.crust

                    Text {
                        anchors.centerIn: parent
                        text: "󰓷"
                        color: Theme.surface1
                        font.family: "MonaspiceKr Nerd Font"
                        font.pixelSize: 64
                    }

                    // Capture only while someone is looking at it.
                    Loader {
                        anchors.fill: parent
                        active: popup.visible && IpadScreenStatus.previewScreen !== null
                        sourceComponent: ScreencopyView {
                            captureSource: IpadScreenStatus.previewScreen
                            live: true
                            paintCursor: true
                        }
                    }
                }
            }
        }
    }
}
