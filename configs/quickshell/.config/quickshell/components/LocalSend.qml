pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import ".."
import "../services"

MouseArea {
    id: root
    required property LocalSendService service
    required property string screenName
    readonly property var dataModel: service.snapshot
    readonly property string status: service.status
    readonly property bool waiting: status === "waiting"
    readonly property string requestId: waiting ? dataModel.id ?? "" : ""
    readonly property bool receiving: status === "sending"
    readonly property bool hasFile: !!dataModel.id && status !== "closed"
    readonly property color accent: waiting ? Theme.peach : receiving ? Theme.teal
        : status === "closed" || status === "offline" ? Theme.overlay1 : Theme.mauve
    readonly property real fraction: dataModel.total ? Math.min(1, dataModel.bytes / dataModel.total) : 0
    readonly property real speed: dataModel.start ? dataModel.bytes * 1000 / Math.max(1, Date.now() - dataModel.start) : 0

    function size(bytes: real): string {
        const unit = Math.min(3, Math.floor(Math.log2(Math.max(1, bytes)) / 10));
        return (bytes / Math.pow(1024, unit)).toFixed(unit ? 1 : 0) + " " + ["Б", "КБ", "МБ", "ГБ"][unit];
    }

    onRequestIdChanged: {
        if (!requestId) return;
        const screens = Quickshell.screens.filter(s => s.name !== "IPAD" && s.name !== "IPHONE");
        const focused = Hyprland.focusedMonitor?.name;
        const target = screens.find(s => s.name === focused) ?? screens[0];
        popup.automatic = visible && screenName === target?.name;
        popup.visible = popup.automatic;
    }

    Timer {
        interval: 3000
        running: popup.automatic && !root.waiting && !root.receiving
        onTriggered: popup.visible = false
    }

    Layout.fillHeight: true
    implicitWidth: indicator.implicitWidth
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: event => {
        if (event.button === Qt.RightButton || status === "closed")
            service.send("open");
        else
            popup.visible = !popup.visible;
    }
    onVisibleChanged: {
        if (!visible) popup.visible = false;
    }
    Accessible.name: "LocalSend"
    Accessible.role: Accessible.Button
    Accessible.onPressAction: popup.visible = !popup.visible

    RowLayout {
        id: indicator
        anchors.centerIn: parent
        spacing: 6

        Canvas {
            implicitWidth: 20
            implicitHeight: 20
            property color ink: root.accent
            onInkChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = ctx.strokeStyle = ink;
                ctx.lineWidth = 2;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(10, 10, 2.25, 0, 2 * Math.PI);
                ctx.fill();
                for (const radius of [5, 9]) {
                    for (const angle of [0, Math.PI]) {
                        ctx.beginPath();
                        ctx.arc(10, 10, radius, angle - Math.PI / 4, angle + Math.PI / 4);
                        ctx.stroke();
                    }
                }
            }
        }

        Text {
            visible: root.waiting || root.receiving
            color: root.accent
            font.family: "MonaspiceKr Nerd Font"
            font.pixelSize: 14
            text: root.waiting ? "1" : Math.floor(root.fraction * 100) + "%"
        }
    }

    component Label: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        maximumLineCount: 1
        elide: Text.ElideMiddle
        color: Theme.text
        font.pixelSize: 14
    }

    component Action: Rectangle {
        id: button
        required property string title
        required property string action
        property bool primary: false
        Layout.fillWidth: true
        implicitHeight: 34
        radius: 9
        color: primary ? Theme.mauve : Theme.surface0
        opacity: mouse.containsMouse ? 0.8 : 1
        Text {
            anchors.centerIn: parent
            color: button.primary ? Theme.base : Theme.text
            text: button.title
            font.pixelSize: 14
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.service.send(button.action);
                if (button.action !== "accept") popup.visible = false;
            }
        }
    }

    BarPopup {
        id: popup
        property bool automatic: false
        onVisibleChanged: {
            if (!visible) automatic = false;
        }
        anchorItem: root
        visible: false
        implicitWidth: 310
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
                spacing: 10
                Label {
                    font.bold: true
                    color: root.accent
                    text: ({
                        waiting: "Запрос на приём", sending: "Приём файлов",
                        finished: "Получено", finishedWithErrors: "Ошибка приёма",
                        canceledBySender: "Отправитель отменил передачу",
                        offline: "Приём выключен", closed: "Нет связи с LocalSend"
                    })[root.status] ?? "LocalSend"
                }
                Label {
                    visible: root.hasFile || root.status === "idle"
                    text: root.hasFile ? root.dataModel.sender + "  ·  " + (root.dataModel.ip ?? "")
                        : "Готов к приёму  ·  " + (root.dataModel.alias ?? "")
                }
                RowLayout {
                    visible: root.hasFile
                    Label { text: root.dataModel.name ?? "" }
                    Label {
                        Layout.fillWidth: false
                        color: Theme.subtext0
                        text: (root.dataModel.count > 1 ? "+" + (root.dataModel.count - 1) + "  ·  " : "")
                            + root.size(root.dataModel.total ?? 0)
                    }
                }
                Rectangle {
                    visible: root.receiving
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Theme.surface0
                    Rectangle {
                        width: parent.width * root.fraction
                        height: parent.height
                        color: Theme.teal
                        radius: 3
                    }
                }
                Label {
                    visible: root.receiving
                    color: Theme.subtext0
                    text: root.speed > 0 ? root.size(root.speed) + "/с  ·  Осталось ≈ "
                        + Math.ceil((root.dataModel.total - root.dataModel.bytes) / root.speed) + " с" : "Ожидание данных…"
                }
                RowLayout {
                    spacing: 8
                    Action {
                        visible: root.waiting || root.receiving
                        title: root.waiting ? "Отклонить" : "Отменить"
                        action: root.waiting ? "decline" : "cancel"
                    }
                    Action {
                        primary: true
                        title: root.waiting ? "Принять" : root.receiving ? "Подробнее" : "Открыть LocalSend"
                        action: root.waiting ? "accept" : "open"
                    }
                }
            }
        }
    }
}
