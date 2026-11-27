import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "."
import "./components"

Rectangle {
    id: root
    color: Theme.base
    property var screen
    property var pomoState
    property var notificationController
    property string hostname: ""
    required property BarWidgetSettings widgetSettings
    readonly property var widgetOverrides: widgetSettings?.overrides ?? ({})

    // Defaults after ?? can depend on the hostname.
    readonly property bool showWorkspaces: widgetOverrides.showWorkspaces ?? true
    readonly property bool showMedia: widgetOverrides.showMedia ?? true
    readonly property bool showNetworkSpeed: widgetOverrides.showNetworkSpeed ?? (hostname !== "archlinux")
    readonly property bool showCodexUsage: widgetOverrides.showCodexUsage ?? true
    readonly property bool showWifi: widgetOverrides.showWifi ?? (hostname === "archlinux")
    readonly property bool showHsflVpn: widgetOverrides.showHsflVpn ?? (hostname !== "archlinux")
    readonly property bool showPs5: widgetOverrides.showPs5 ?? (hostname === "archlinux")
    readonly property bool showLanMouse: widgetOverrides.showLanMouse ?? (hostname !== "archlinux")
    readonly property bool showPomodoro: widgetOverrides.showPomodoro ?? true
    readonly property bool showVolume: widgetOverrides.showVolume ?? true
    readonly property bool showMicrophone: widgetOverrides.showMicrophone ?? true
    readonly property bool showBluetooth: widgetOverrides.showBluetooth ?? true
    readonly property bool showBattery: widgetOverrides.showBattery ?? true
    readonly property bool showKeyboardLayout: widgetOverrides.showKeyboardLayout ?? true
    readonly property bool showNotificationIndicator: widgetOverrides.showNotificationIndicator ?? (hostname !== "archlinux")

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 25
        anchors.rightMargin: 25
        spacing: 15

        Workspaces {
            visible: root.showWorkspaces
            Layout.alignment: Qt.AlignLeft
            screen: root.screen
        }

        Item {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignCenter

            Media {
                anchors.centerIn: parent
                visible: root.showMedia && player !== null
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: 15

            Loader {
                active: root.showNetworkSpeed
                visible: active
                sourceComponent: NetworkSpeed {}
            }
            CodexUsage { visible: root.showCodexUsage }
            Wifi { visible: root.showWifi }
            Loader {
                Layout.fillHeight: true
                active: root.showHsflVpn
                visible: active
                sourceComponent: HsflVpn {}
            }
            Loader {
                active: root.showPs5
                visible: active
                sourceComponent: Ps5Indicator {}
            }
            Loader {
                Layout.fillHeight: true
                active: root.showLanMouse
                visible: active
                sourceComponent: LanMouse {}
            }
            Loader {
                Layout.fillHeight: true
                active: root.showPomodoro
                visible: active
                sourceComponent: Pomodoro { pomoState: root.pomoState }
            }
            Volume { visible: root.showVolume }
            Microphone { visible: root.showMicrophone }
            Bluetooth { visible: root.showBluetooth }
            Battery { visible: root.showBattery && UPower.displayDevice && UPower.displayDevice.isLaptopBattery }
            KeyboardLayout { visible: root.showKeyboardLayout }
            Loader {
                Layout.fillHeight: true
                active: root.showNotificationIndicator
                visible: active
                sourceComponent: NotificationIndicator {
                    id: indicator
                    notificationCenter: root.notificationController
                    screen: root.screen

                    Component.onDestruction: {
                        if (notificationCenter?.activeAnchor === indicator)
                            notificationCenter.activeAnchor = root
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.surface0
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        // Shift preserves the right-click actions on Pomodoro and LanMouse.
        onPressed: mouse => mouse.accepted = !(mouse.modifiers & Qt.ShiftModifier)
        onClicked: mouse => root.widgetSettings.openAt(root, mouse.x)
    }
}
