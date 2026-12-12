import Quickshell
import Quickshell.Bluetooth
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "."
import "./components"

ShellRoot {
    id: shellRoot

    FileView {
        id: hostnameFile
        path: "/proc/sys/kernel/hostname"
        blockLoading: true
        printErrors: false
    }

    NotificationCenter {
        id: notificationCenter
        pomodoro: globalPomoState
    }

    BarWidgetSettings {
        id: barWidgetSettings
        isLaptop: hostnameFile.text().trim() === "gklaptop"
    }

    AppLauncher {}
    GameLauncher {}
    EnergyMeter {}
    ScreenTime {}
    Ps5LaunchWindow {}

    Connections {
        target: hostnameFile.text().trim() === "archlinux"
            ? Bluetooth.devices.values.find(device => device.address === "34:6F:3F:F3:28:99") ?? null
            : null

        function onConnectedChanged() {
            if (target.paired && target.connected)
                DesktopEntries.byId("ps5-pro-hdmi")?.execute();
        }
    }

    Pomodoro.TimerLogic {
        id: globalPomoState
    }

    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: window
            required property var modelData
            screen: modelData
            visible: modelData.name !== "IPAD" && modelData.name !== "IPHONE"

            WlrLayershell.layer: WlrLayershell.Bottom

            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: 40
            color: "transparent"

            Bar {
                id: bar
                anchors.fill: parent
                screen: modelData
                hostname: hostnameFile.text().trim()
                widgetSettings: barWidgetSettings
                pomoState: globalPomoState
                notificationController: notificationCenter

                Component.onCompleted: {
                    if (window.visible) notificationCenter.registerAnchor(bar, modelData)
                }
            }
        }
    }
}
