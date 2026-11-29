pragma ComponentBehavior: Bound

import Quickshell
import QtCore
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "."

PopupWindow {
    id: root

    readonly property var labels: ({
        showWorkspaces: "Рабочие столы",
        showMedia: "Медиа",
        showNetworkSpeed: "Скорость сети",
        showCodexUsage: "Использование Codex",
        showWifi: "Wi-Fi",
        showHsflVpn: "HSFL VPN",
        showPs5: "PS5 Pro",
        showLanMouse: "LanMouse",
        showPomodoro: "Pomodoro",
        showVolume: "Громкость",
        showMicrophone: "Микрофон",
        showCpu: "Процессор",
        showBluetooth: "Bluetooth",
        showBattery: "Батарея",
        showKeyboardLayout: "Раскладка клавиатуры",
        showNotificationIndicator: "Уведомления"
    })
    property var overrides: ({})

    implicitWidth: 420
    implicitHeight: layout.implicitHeight + 32
    color: "transparent"
    visible: false
    grabFocus: true

    function openAt(bar: Item, x: real): void {
        root.visible = false;
        root.anchor.item = bar;
        root.anchor.rect.x = Math.round(Math.max(0, Math.min(x, bar.width - root.implicitWidth)));
        root.anchor.rect.y = bar.height + 4;
        root.visible = true;
    }

    function setWidgetVisible(key: string, visible: bool): void {
        const updated = Object.assign({}, root.overrides);
        updated[key] = visible;
        root.overrides = updated;
        settings.setValue(key, visible ? "on" : "off");
        settings.sync();
    }

    Settings {
        id: settings
        location: "file://" + Quickshell.statePath("bar-widgets.ini")
    }

    Component.onCompleted: {
        const saved = {};
        for (const key of Object.keys(root.labels)) {
            const value = settings.value(key);
            if (value === "on" || value === "off")
                saved[key] = value === "on";
        }
        root.overrides = saved;
    }

    Shortcut {
        sequence: "Escape"
        onActivated: root.visible = false
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.color: Theme.surface1
        radius: 8

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: 16
            spacing: 10

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "Виджеты панели"
                    color: Theme.text
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }

                Controls.ToolButton {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    text: "×"
                    Accessible.name: "Закрыть"
                    font.pixelSize: 20
                    palette.buttonText: Theme.text
                    palette.button: Theme.surface0
                    palette.mid: Theme.surface1
                    palette.highlight: Theme.blue
                    onClicked: root.visible = false
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 12
                rowSpacing: 0

                Repeater {
                    model: Object.keys(root.labels)

                    delegate: Controls.CheckBox {
                        required property string modelData

                        Layout.fillWidth: true
                        text: root.labels[modelData]
                        checked: root.anchor.item !== null && root.anchor.item[modelData]
                        onToggled: root.setWidgetVisible(modelData, checked)
                        font.pixelSize: 13
                        palette.windowText: Theme.text
                        palette.text: Theme.blue
                        palette.base: Theme.surface0
                        palette.light: Theme.surface1
                        palette.mid: Theme.surface2
                        palette.highlight: Theme.blue
                    }
                }
            }
        }
    }
}
