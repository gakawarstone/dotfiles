pragma ComponentBehavior: Bound

import Quickshell
import QtCore
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "."
import "./components"

PopupWindow {
    id: root

    required property bool isPc
    required property bool isLaptop
    property bool ready: false
    readonly property var widgets: ({
        showWorkspaces: { label: "Рабочие столы", shown: true },
        center: { label: "По центру" },
        showMedia: { label: "Медиа", shown: !isPc },
        right: { label: "Справа" },
        showNetworkSpeed: { label: "Скорость сети", shown: !isPc && !isLaptop },
        showCodexUsage: { label: "Использование Codex и Claude", shown: true },
        showWifi: { label: "Wi-Fi", shown: isLaptop },
        showHsflVpn: { label: "HSFL VPN", shown: !isPc },
        showPs5: { label: "PS5 Pro", shown: isPc },
        showLanMouse: { label: "LanMouse", shown: !isPc && !isLaptop },
        showPomodoro: { label: "Pomodoro", shown: !isLaptop },
        showVolume: { label: "Громкость", shown: !isPc && !isLaptop },
        showMicrophone: { label: "Микрофон", shown: !isLaptop },
        showCpu: { label: "Процессор", shown: isLaptop },
        showBluetooth: { label: "Bluetooth", shown: true },
        showLocalSend: { label: "LocalSend", shown: !isPc },
        showIpadScreen: { label: "Экран iPad", shown: true },
        showBattery: { label: "Батарея", shown: true },
        showKeyboardLayout: { label: "Раскладка клавиатуры", shown: true },
        showNotificationIndicator: { label: "Уведомления", shown: !isLaptop },
        showCat: { label: "Кот", shown: true }
    })
    property var overrides: ({})
    readonly property var defaultOrder: {
        // The cat walks in the free space and has no position of its own.
        const keys = Object.keys(widgets).filter(key => key !== "showCat");
        if (isPc) {
            const first = ["showNotificationIndicator", "showLocalSend", "showIpadScreen", "showHsflVpn"];
            const rest = keys.filter(key => !first.includes(key));
            rest.splice(rest.indexOf("right") + 1, 0, ...first);
            return rest;
        }
        if (isLaptop) {
            keys.splice(keys.indexOf("showWifi"), 1);
            keys.splice(keys.indexOf("showCpu"), 0, "showWifi");
        }
        return keys;
    }
    property var order: defaultOrder

    implicitWidth: 400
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

    function isShown(key: string): bool {
        return overrides[key] ?? widgets[key]?.shown ?? false
    }

    function setWidgetVisible(key: string, visible: bool): void {
        const updated = Object.assign({}, root.overrides);
        updated[key] = visible;
        root.overrides = updated;
        settings.setValue(key, visible ? "on" : "off");
        settings.sync();
    }

    function saveOrder(keys: var): void {
        root.order = keys;
        settings.setValue("order", keys.join(" "));
        settings.sync();
    }

    function moveWidget(from: int, to: int): void {
        if (from === to || to < 0 || to >= order.length)
            return;
        const keys = order.slice();
        keys.splice(to, 0, keys.splice(from, 1)[0]);
        saveOrder(keys);
    }

    Settings {
        id: settings
        location: "file://" + Quickshell.statePath("bar-widgets.ini")
    }

    Component.onCompleted: {
        const saved = {};
        for (const key of Object.keys(root.widgets)) {
            if (key === "center" || key === "right")
                continue;
            const value = settings.value(key);
            if (value === "on" || value === "off")
                saved[key] = value === "on";
        }
        root.overrides = saved;

        const keys = String(settings.value("order", "")).split(" ")
            .filter((key, i, all) => root.defaultOrder.includes(key) && all.indexOf(key) === i);
        if (!keys.includes("showLocalSend") && keys.includes("showBluetooth"))
            keys.splice(keys.indexOf("showBluetooth") + 1, 0, "showLocalSend");
        if (!keys.includes("showIpadScreen") && keys.includes("showLocalSend"))
            keys.splice(keys.indexOf("showLocalSend") + 1, 0, "showIpadScreen");
        if (keys.includes("center") && keys.indexOf("center") < keys.indexOf("right"))
            root.order = keys.concat(root.defaultOrder.filter(key => !keys.includes(key)));
        root.ready = true;
    }

    component WidgetToggle: Controls.CheckBox {
        id: toggle
        required property string key
        padding: 4
        spacing: 9
        text: root.widgets[key]?.label ?? ""
        checked: root.isShown(key)
        onToggled: root.setWidgetVisible(key, checked)
        font.pixelSize: 13
        palette.windowText: checked ? Theme.text : Theme.subtext0
        indicator: Rectangle {
            x: toggle.leftPadding
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 17
            implicitHeight: 17
            radius: 4
            color: toggle.checked ? Theme.blue : Theme.surface0
            border.color: toggle.visualFocus ? Theme.text : toggle.checked ? Theme.blue : Theme.surface2

            Text {
                anchors.centerIn: parent
                visible: toggle.checked
                text: "✓"
                color: Theme.base
                font.bold: true
                font.pixelSize: 13
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: root.visible = false
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.color: Theme.surface1
        radius: 12

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    Layout.fillWidth: true
                    text: "Виджеты панели"
                    color: Theme.text
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }

                BarSettingsButton {
                    implicitWidth: implicitContentWidth + 16
                    text: "Сбросить порядок"
                    font.pixelSize: 12
                    enabled: root.order.join() !== root.defaultOrder.join()
                    onClicked: root.saveOrder(root.defaultOrder)
                }

                BarSettingsButton {
                    text: "×"
                    Accessible.name: "Закрыть"
                    font.pixelSize: 20
                    onClicked: root.visible = false
                }
            }

            Text {
                text: "Перетаскивайте за ⠿ или используйте стрелки"
                font.pixelSize: 13
                color: Theme.subtext0
            }

            Flickable {
                id: list
                readonly property int rowHeight: 30
                property var draggedRow: null
                readonly property int from: draggedRow?.index ?? -1
                readonly property int to: draggedRow ? Math.round(draggedRow.dragY / rowHeight) : -1

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, (root.screen?.height ?? 800) - 160)
                contentHeight: (root.order.length + 1) * rowHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {}

                Repeater {
                    model: root.order.length + 1

                    delegate: Rectangle {
                        id: row
                        required property int index
                        readonly property string key: index === 0 ? "left" : root.order[index - 1]
                        readonly property bool header: key === "left" || key === "center" || key === "right"
                        readonly property bool dragging: list.draggedRow === row
                        readonly property real dragY: Math.max(height,
                            Math.min(index * height + drag.activeTranslation.y, list.contentHeight - height))

                        width: list.width - 6
                        height: list.rowHeight
                        z: dragging ? 1 : 0
                        y: {
                            if (dragging)
                                return dragY;
                            if (index > list.from && index <= list.to)
                                return (index - 1) * height;
                            if (index < list.from && index >= list.to)
                                return (index + 1) * height;
                            return index * height;
                        }
                        color: dragging ? Theme.surface1 : hover.hovered && !header ? Theme.surface0 : "transparent"
                        radius: 6
                        HoverHandler { id: hover }

                        Text {
                            visible: row.header
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.index === 0 ? "Слева" : root.widgets[row.key].label
                            color: Theme.mauve
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        RowLayout {
                            anchors.fill: parent
                            visible: !row.header
                            spacing: 2

                            Text {
                                Layout.preferredWidth: 26
                                Layout.fillHeight: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "⠿"
                                color: Theme.overlay2
                                font.pixelSize: 17
                                HoverHandler { cursorShape: Qt.OpenHandCursor }
                                DragHandler {
                                    id: drag
                                    target: null
                                    xAxis.enabled: false
                                    dragThreshold: 4
                                    cursorShape: Qt.ClosedHandCursor
                                    onActiveChanged: {
                                        if (active) {
                                            list.draggedRow = row;
                                        } else {
                                            root.moveWidget(list.from - 1, list.to - 1);
                                            list.draggedRow = null;
                                        }
                                    }
                                }
                            }

                            WidgetToggle {
                                Layout.fillWidth: true
                                key: row.header ? "" : row.key
                            }

                            BarSettingsButton {
                                text: "↑"
                                Accessible.name: "Переместить выше"
                                enabled: row.index > 1
                                onClicked: root.moveWidget(row.index - 1, row.index - 2)
                            }
                            BarSettingsButton {
                                text: "↓"
                                Accessible.name: "Переместить ниже"
                                enabled: row.index < root.order.length
                                onClicked: root.moveWidget(row.index - 1, row.index)
                            }
                        }
                    }
                }
            }

            Text {
                text: "В свободном месте"
                color: Theme.mauve
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            WidgetToggle {
                Layout.fillWidth: true
                Layout.leftMargin: 28
                key: "showCat"
            }
        }
    }
}
