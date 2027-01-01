import Quickshell
import Quickshell.Bluetooth
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "."
import "./components"
import "./services"

ShellRoot {
    id: shellRoot

    readonly property string hostname: hostnameFile.text().trim()
    // The PC is called archlinux on Arch and gkpc on NixOS.
    readonly property bool isPc: hostname === "archlinux" || hostname === "gkpc"
    readonly property bool isLaptop: hostname === "gklaptop"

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
        isPc: shellRoot.isPc
        isLaptop: shellRoot.isLaptop
    }

    UsageStatus {
        id: codexStatus
        name: "Codex"
        script: "scripts/codex-usage.py"
        active: barWidgetSettings.ready && barWidgetSettings.isShown("showCodexUsage")
    }

    UsageStatus {
        id: claudeStatus
        name: "Claude"
        script: "scripts/claude-usage.py"
        // Anthropic rate-limits this endpoint. The script caches responses, so
        // most of these polls do not reach the API.
        active: codexStatus.active
    }

    LocalSendService {
        id: localSendService
        active: barWidgetSettings.ready && barWidgetSettings.isShown("showLocalSend")
    }

    MediaSpectrum {
        id: mediaSpectrum
        active: barWidgetSettings.ready && barWidgetSettings.isShown("showMedia")
    }

    AppLauncher {}
    GameLauncher {}
    EnergyMeter {}
    ScreenTime {}
    Ps5LaunchWindow {}
    IpadDock {}
    // dictate is only installed on the PC.
    DictationOverlay { active: shellRoot.isPc }

    Connections {
        target: shellRoot.isPc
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
            visible: modelData.name !== "IPAD"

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
                codexSnapshot: codexStatus.snapshot
                claudeSnapshot: claudeStatus.snapshot
                spectrum: mediaSpectrum.levels
                localSend: localSendService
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
