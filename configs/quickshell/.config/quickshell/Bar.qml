pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "."
import "./components"
import "./services"

Rectangle {
    id: root
    color: Theme.base
    property var screen
    property var pomoState
    property var notificationController
    required property BarWidgetSettings widgetSettings
    required property var codexSnapshot
    required property var claudeSnapshot
    required property var spectrum
    required property LocalSendService localSend
    readonly property var order: widgetSettings.order

    AudioPopup {
        id: audioPopup
        anchorItem: root
        visible: false
    }

    GridLayout {
        id: groups
        anchors.fill: parent
        anchors.leftMargin: 25
        anchors.rightMargin: 25
        columnSpacing: 15

        // Two flexible columns separate the three groups without recreating widgets.
        Item {
            id: leftGap
            Layout.column: root.order.indexOf("center")
            Layout.fillWidth: true
        }
        Item {
            id: rightGap
            Layout.column: root.order.indexOf("right")
            Layout.fillWidth: true
        }
        Workspaces {
            Layout.column: root.order.indexOf("showWorkspaces")
            visible: root.widgetSettings.isShown("showWorkspaces")
            screen: root.screen
        }
        Media {
            levels: root.spectrum
            Layout.column: root.order.indexOf("showMedia")
            visible: root.widgetSettings.isShown("showMedia") && player !== null
        }
        Loader {
            Layout.column: root.order.indexOf("showNetworkSpeed")
            active: root.widgetSettings.isShown("showNetworkSpeed")
            visible: active
            sourceComponent: NetworkSpeed {}
        }
        AiUsage {
            codex: root.codexSnapshot
            claude: root.claudeSnapshot
            Layout.column: root.order.indexOf("showCodexUsage")
            visible: root.widgetSettings.isShown("showCodexUsage")
        }
        Loader {
            Layout.column: root.order.indexOf("showWifi")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showWifi")
            visible: active
            sourceComponent: Wifi {}
        }
        Loader {
            Layout.column: root.order.indexOf("showHsflVpn")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showHsflVpn")
            visible: active
            sourceComponent: HsflVpn {}
        }
        Loader {
            Layout.column: root.order.indexOf("showPs5")
            active: root.widgetSettings.isShown("showPs5")
            visible: active
            sourceComponent: Ps5Indicator {}
        }
        Loader {
            Layout.column: root.order.indexOf("showLanMouse")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showLanMouse")
            visible: active
            sourceComponent: LanMouse {}
        }
        Loader {
            Layout.column: root.order.indexOf("showPomodoro")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showPomodoro")
            visible: active
            sourceComponent: Pomodoro { pomoState: root.pomoState }
        }
        Loader {
            Layout.column: root.order.indexOf("showVolume")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showVolume")
            visible: active
            sourceComponent: Volume { popup: audioPopup }
        }
        Loader {
            Layout.column: root.order.indexOf("showMicrophone")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showMicrophone")
            visible: active
            sourceComponent: Microphone { popup: audioPopup }
        }
        Loader {
            Layout.column: root.order.indexOf("showCpu")
            active: root.widgetSettings.isShown("showCpu")
            visible: active
            sourceComponent: Cpu {}
        }
        Bluetooth {
            Layout.column: root.order.indexOf("showBluetooth")
            visible: root.widgetSettings.isShown("showBluetooth")
        }
        LocalSend {
            Layout.column: root.order.indexOf("showLocalSend")
            visible: root.widgetSettings.isShown("showLocalSend")
            service: root.localSend
            screenName: root.screen.name
        }
        IpadScreen {
            Layout.column: root.order.indexOf("showIpadScreen")
            visible: root.widgetSettings.isShown("showIpadScreen") && IpadScreenStatus.installed
        }
        Battery {
            Layout.column: root.order.indexOf("showBattery")
            visible: root.widgetSettings.isShown("showBattery") && UPower.displayDevice && UPower.displayDevice.isLaptopBattery
        }
        KeyboardLayout {
            Layout.column: root.order.indexOf("showKeyboardLayout")
            visible: root.widgetSettings.isShown("showKeyboardLayout")
        }
        Loader {
            Layout.column: root.order.indexOf("showNotificationIndicator")
            Layout.fillHeight: true
            active: root.widgetSettings.isShown("showNotificationIndicator") && root.notificationController?.historyCount > 0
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

    Loader {
        // Both gaps form one space when the center group is empty.
        readonly property bool joined: rightGap.x - leftGap.x - leftGap.width <= groups.columnSpacing + 1
        readonly property Item gap: leftGap.width >= rightGap.width ? leftGap : rightGap
        x: groups.x + (joined ? leftGap.x : gap.x)
        width: joined ? rightGap.x + rightGap.width - leftGap.x : gap.width
        height: parent.height
        active: root.widgetSettings.isShown("showCat")
        sourceComponent: BarCat {
            pomoState: root.pomoState
            notificationController: root.notificationController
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
