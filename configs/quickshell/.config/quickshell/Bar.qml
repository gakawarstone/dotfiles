pragma ComponentBehavior: Bound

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
    readonly property bool isLaptop: widgetSettings.isLaptop
    readonly property var order: widgetSettings.order
    readonly property var widgetOverrides: widgetSettings?.overrides ?? ({})

    // Defaults after ?? can depend on the hostname.
    readonly property bool showWorkspaces: widgetOverrides.showWorkspaces ?? true
    readonly property bool showMedia: widgetOverrides.showMedia ?? true
    readonly property bool showNetworkSpeed: widgetOverrides.showNetworkSpeed ?? (hostname !== "archlinux" && !isLaptop)
    readonly property bool showCodexUsage: widgetOverrides.showCodexUsage ?? true
    readonly property bool showWifi: widgetOverrides.showWifi ?? (hostname === "archlinux" || isLaptop)
    readonly property bool showHsflVpn: widgetOverrides.showHsflVpn ?? (hostname !== "archlinux")
    readonly property bool showPs5: widgetOverrides.showPs5 ?? (hostname === "archlinux")
    readonly property bool showLanMouse: widgetOverrides.showLanMouse ?? (hostname !== "archlinux" && !isLaptop)
    readonly property bool showPomodoro: widgetOverrides.showPomodoro ?? !isLaptop
    readonly property bool showVolume: widgetOverrides.showVolume ?? !isLaptop
    readonly property bool showMicrophone: widgetOverrides.showMicrophone ?? !isLaptop
    readonly property bool showCpu: widgetOverrides.showCpu ?? isLaptop
    readonly property bool showBluetooth: widgetOverrides.showBluetooth ?? true
    readonly property bool showBattery: widgetOverrides.showBattery ?? true
    readonly property bool showKeyboardLayout: widgetOverrides.showKeyboardLayout ?? true
    readonly property bool showNotificationIndicator: widgetOverrides.showNotificationIndicator ?? (hostname !== "archlinux" && !isLaptop)

    AudioPopup {
        id: audioPopup
        anchorItem: root
        visible: false
    }

    GridLayout {
        anchors.fill: parent
        anchors.leftMargin: 25
        anchors.rightMargin: 25
        columnSpacing: 15

        // Two flexible columns separate the three groups without recreating widgets.
        Item {
            Layout.column: root.order.indexOf("center")
            Layout.fillWidth: true
        }
        Item {
            Layout.column: root.order.indexOf("right")
            Layout.fillWidth: true
        }
        Workspaces {
            Layout.column: root.order.indexOf("showWorkspaces")
            visible: root.showWorkspaces
            screen: root.screen
        }
        Media {
            Layout.column: root.order.indexOf("showMedia")
            visible: root.showMedia && player !== null
        }
        Loader {
            Layout.column: root.order.indexOf("showNetworkSpeed")
            active: root.showNetworkSpeed
            visible: active
            sourceComponent: NetworkSpeed {}
        }
        CodexUsage {
            Layout.column: root.order.indexOf("showCodexUsage")
            visible: root.showCodexUsage
        }
        Loader {
            Layout.column: root.order.indexOf("showWifi")
            Layout.fillHeight: true
            active: root.showWifi
            visible: active
            sourceComponent: Wifi {}
        }
        Loader {
            Layout.column: root.order.indexOf("showHsflVpn")
            Layout.fillHeight: true
            active: root.showHsflVpn
            visible: active
            sourceComponent: HsflVpn {}
        }
        Loader {
            Layout.column: root.order.indexOf("showPs5")
            active: root.showPs5
            visible: active
            sourceComponent: Ps5Indicator {}
        }
        Loader {
            Layout.column: root.order.indexOf("showLanMouse")
            Layout.fillHeight: true
            active: root.showLanMouse
            visible: active
            sourceComponent: LanMouse {}
        }
        Loader {
            Layout.column: root.order.indexOf("showPomodoro")
            Layout.fillHeight: true
            active: root.showPomodoro
            visible: active
            sourceComponent: Pomodoro { pomoState: root.pomoState }
        }
        Loader {
            Layout.column: root.order.indexOf("showVolume")
            Layout.fillHeight: true
            active: root.showVolume
            visible: active
            sourceComponent: Volume { popup: audioPopup }
        }
        Loader {
            Layout.column: root.order.indexOf("showMicrophone")
            Layout.fillHeight: true
            active: root.showMicrophone
            visible: active
            sourceComponent: Microphone { popup: audioPopup }
        }
        Loader {
            Layout.column: root.order.indexOf("showCpu")
            active: root.showCpu
            visible: active
            sourceComponent: Cpu {}
        }
        Bluetooth {
            Layout.column: root.order.indexOf("showBluetooth")
            visible: root.showBluetooth
        }
        Battery {
            Layout.column: root.order.indexOf("showBattery")
            visible: root.showBattery && UPower.displayDevice && UPower.displayDevice.isLaptopBattery
        }
        KeyboardLayout {
            Layout.column: root.order.indexOf("showKeyboardLayout")
            visible: root.showKeyboardLayout
        }
        Loader {
            Layout.column: root.order.indexOf("showNotificationIndicator")
            Layout.fillHeight: true
            active: root.showNotificationIndicator && root.notificationController?.historyCount > 0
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
