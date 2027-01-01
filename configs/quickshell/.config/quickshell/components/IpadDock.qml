pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Touch controls for the iPad screen. Moonlight sends taps as mouse clicks, and
// a long press as a right click, so every action is a single tap.
Variants {
    id: root

    // null is a separator. The actions are in hypr/hosts/ipad-dock.lua.
    readonly property var buttons: [
        { action: "launcher", label: "Лаунчер", color: "mauve", path: "M-11-11h8v8h-8zM3-11h8v8h-8zM-11 3h8v8h-8zM3 3h8v8h-8z" },
        { action: "terminal", label: "Терминал", path: "M-11-8l8 8l-8 8M1 9h11" },
        null,
        { action: "left", label: "Окно слева", path: "M5-11l-11 11l11 11" },
        { action: "right", label: "Окно справа", path: "M-5-11l11 11l-11 11" },
        { action: "width", label: "Ширина окна", path: "M-13 0h26M-7-6l-6 6l6 6M7-6l6 6l-6 6" },
        null,
        { action: "page_up", label: "Листать вверх", path: "M0 12v-23M-9-2l9-9l9 9" },
        { action: "page_down", label: "Листать вниз", path: "M0-12v23M-9 2l9 9l9-9" },
        null,
        { action: "close", label: "Закрыть окно", color: "red", path: "M-9-9l18 18M9-9l-18 18" }
    ]

    model: Quickshell.screens.filter(screen => screen.name === "IPAD")

    PanelWindow {
        id: window
        required property var modelData
        screen: modelData

        WlrLayershell.namespace: "ipad-dock"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors.bottom: true
        margins.bottom: 8
        implicitWidth: row.implicitWidth + 20
        implicitHeight: 74
        exclusiveZone: implicitHeight
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: Theme.mantle
            border.color: Theme.surface2

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: root.buttons

                    Loader {
                        id: slot
                        required property var modelData
                        sourceComponent: modelData ? button : separator

                        Component {
                            id: separator
                            Item {
                                implicitWidth: 6
                                implicitHeight: 56
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 2
                                    height: 40
                                    radius: 1
                                    color: Theme.surface2
                                }
                            }
                        }

                        Component {
                            id: button
                            IpadDockButton {
                                action: slot.modelData.action
                                label: slot.modelData.label
                                path: slot.modelData.path
                                color: Theme[slot.modelData.color ?? "text"]
                            }
                        }
                    }
                }
            }
        }
    }
}
