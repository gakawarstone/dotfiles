pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import "."
import "./components"
import "components/NotificationGroups.js" as Groups

Scope {
    id: root

    required property var pomodoro
    property bool centerOpen: false
    property var activeScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    property var activeAnchor: null
    property bool pomodoroToastHidden: false
    readonly property bool pomodoroPending: pomodoro ? pomodoro.waitingForStart : false
    property var history: []
    property int localId: 0
    // Start Wayland window discovery before the first notification click.
    readonly property var toplevels: ToplevelManager.toplevels.values
    readonly property var tracked: notificationServer.trackedNotifications.values
    property var popupIds: []
    readonly property var liveGroups: Groups.groups(tracked.filter(n => popupIds.includes(n.id)))
    readonly property int historyCount: history.length + (pomodoroPending ? 1 : 0)
    readonly property bool pomodoroIsRest: pomodoro ? pomodoro.mode === "rest" : false
    readonly property string pomodoroBody: pomodoroIsRest ? "Время отдохнуть." : "Перерыв окончен."
    readonly property string pomodoroIllustration: pomodoroIsRest ? "coffee" : "bell"
    readonly property string pomodoroAccent: pomodoroIsRest ? "#b4e9c2" : ""

    GKNetMonitor {
        id: homeNetwork
    }

    function registerAnchor(anchorItem, screen) {
        if (!activeAnchor) {
            activeAnchor = anchorItem
            if (screen) activeScreen = screen
        }
    }

    function toggle(anchorItem, screen) {
        if (anchorItem) activeAnchor = anchorItem
        if (screen) activeScreen = screen
        centerOpen = !centerOpen
    }

    function closeCenter() {
        centerOpen = false
    }

    function clearHistory() {
        removeHistory(history)
    }

    function removeHistory(entries) {
        const ids = new Set(entries.map(n => n.id))
        history = history.filter(n => !ids.has(n.id))
        for (const n of tracked.filter(n => ids.has(n.id))) n.dismiss()
    }

    function defaultAction(notification) {
        return notification?.actions.find(action => action.identifier === "default")
    }

    function activate(notification, entries) {
        const action = defaultAction(notification)
        const latest = entries[entries.length - 1]
        if (!action && !Groups.isT3(latest)) return

        // Hyprland can ignore focus requests from background applications.
        const appId = Groups.isTelegram(latest) ? /^(org\.telegram\.desktop(\..*)?|telegramdesktop)$/i
            : Groups.isT3(latest) ? /^(com\.t3tools\.)?t3code(\.nightly)?$/i : null
        const windows = appId ? toplevels.filter(w => appId.test(w.appId)) : []
        const resident = notification?.resident
        closeCenter()
        if (action) action.invoke()
        else Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/open-t3-thread.py"), latest.body])
        if (windows.length === 1) windows[0].activate()
        if (!resident) removeHistory(entries)
    }

    function hidePopups(group) {
        const ids = new Set(group.map(n => n.id))
        popupIds = popupIds.filter(id => !ids.has(id))
        // Expiring a notification also invalidates its action in the history.
        for (const n of group) {
            if (n.transient || !defaultAction(n)) n.expire()
        }
    }

    function timestamp() {
        return Qt.formatTime(new Date(), "HH:mm")
    }

    function ps5Accent(notification) {
        const color = notification.hints["x-ps5-pro-accent"]
        return notification.appName === "PS5 Pro" && typeof color === "string" && /^#[0-9a-f]{6}$/i.test(color)
            ? color : ""
    }

    function remember(notification) {
        if (!popupIds.includes(notification.id)) popupIds = popupIds.concat([notification.id])
        insertHistory({
            "id": notification.id,
            "desktopEntry": notification.desktopEntry,
            "appName": notification.appName || "",
            "appIcon": notification.appIcon || "",
            "image": notification.image || "",
            "summary": notification.summary || "Notification",
            "body": notification.body || "",
            "accentOverride": root.ps5Accent(notification),
            "illustration": "",
            "urgency": notification.urgency,
            "timestamp": timestamp()
        })
    }

    function insertHistory(entry) {
        if (history.some(n => n.id === entry.id))
            history = history.map(n => n.id === entry.id ? entry : n)
        else {
            if (history.length >= 50) removeHistory([history[0]])
            history = history.concat([entry])
        }
    }

    function startPomodoro() {
        if (!pomodoroPending) return

        insertHistory({
            "id": --localId,
            "appName": "Pomodoro",
            "appIcon": "",
            "image": "",
            "summary": "Pomodoro",
            "body": pomodoroBody,
            "accentOverride": pomodoroAccent,
            "illustration": pomodoroIllustration,
            "urgency": NotificationUrgency.Critical,
            "timestamp": timestamp()
        })
        pomodoro.startNext()
    }

    Connections {
        target: root.pomodoro || null
        function onWaitingForStartChanged() { root.pomodoroToastHidden = false }
        function onStartPromptRequested() { root.pomodoroToastHidden = false }
    }

    Component {
        id: pomodoroPrompt

        NotificationCard {
            summary: "Pomodoro"
            body: root.pomodoroBody
            accentOverride: root.pomodoroAccent
            illustration: root.pomodoroIllustration
            urgency: NotificationUrgency.Critical
            actionLabel: root.pomodoroIsRest ? "Начать перерыв" : "Начать работу"
            clickAction: function() { root.startPomodoro() }
            closeAction: root.centerOpen ? null : function() { root.pomodoroToastHidden = true }
        }
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true
            const id = notification.id
            notification.closed.connect(() => root.popupIds = root.popupIds.filter(value => value !== id))
            root.remember(notification)
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle() {
            root.toggle(null, null)
        }

        function clear() {
            root.clearHistory()
        }
    }

    PanelWindow {
        id: toastWindow
        screen: root.activeScreen
        visible: !root.centerOpen && (homeNetwork.alertVisible || pomodoroToast.active
            || root.liveGroups.size > 0)
        color: "transparent"
        implicitWidth: 380
        implicitHeight: toastColumn.implicitHeight
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.namespace: "quickshell-notifications"

        anchors {
            top: true
            right: true
        }

        margins {
            top: 20
            right: 20
        }

        ColumnLayout {
            id: toastColumn
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 8

            NotificationCard {
                visible: homeNetwork.alertVisible
                Layout.fillWidth: true
                illustration: "offline"
                summary: "GKNet без интернета"
                body: "Открой инструкцию и сохрани диагностику FRITZ!Box до перезагрузки."
                urgency: NotificationUrgency.Critical
                clickAction: function() { homeNetwork.openGuide() }
                closeAction: function() { homeNetwork.dismissAlert() }
            }

            Loader {
                id: pomodoroToast
                Layout.fillWidth: true
                active: root.pomodoroPending && !root.pomodoroToastHidden
                visible: active
                sourceComponent: pomodoroPrompt
            }

            Repeater {
                model: notificationServer.trackedNotifications

                delegate: NotificationCard {
                    id: toast
                    required property var modelData
                    readonly property string chatKey: Groups.chatKey(modelData)
                    readonly property var group: root.liveGroups.get(chatKey || modelData.id) || []
                    readonly property bool latest: group[group.length - 1] === modelData

                    visible: latest
                    chat: latest && chatKey ? group : []

                    Layout.fillWidth: true
                    desktopEntry: modelData.desktopEntry
                    appName: modelData.appName
                    appIcon: modelData.appIcon
                    notificationImage: modelData.image
                    summary: modelData.summary
                    body: modelData.body
                    accentOverride: root.ps5Accent(modelData)
                    urgency: modelData.urgency
                    clickAction: isT3 || root.defaultAction(modelData) ? function() { root.activate(modelData, group) } : closeAction
                    closeAction: function() { for (const n of group) n.dismiss() }

                    // Replacements update the tracked object without another onNotification.
                    Connections {
                        target: toast.modelData
                        function onBodyChanged() { root.remember(toast.modelData) }
                        function onSummaryChanged() { root.remember(toast.modelData) }
                    }

                    Timer {
                        interval: toast.modelData.expireTimeout > 0
                            ? Math.max(2000, Math.min(toast.modelData.expireTimeout, 10000))
                            : (toast.urgency === NotificationUrgency.Critical ? 10000 : 6000)
                        running: toast.latest
                        onTriggered: root.hidePopups(toast.group)
                    }
                }
            }
        }
    }

    BarPopup {
        id: centerWindow
        visible: root.centerOpen && root.activeAnchor !== null
        anchorItem: root.activeAnchor
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight

        onVisibleChanged: {
            if (!visible) root.centerOpen = false
        }

        Rectangle {
            id: content
            implicitWidth: 400
            implicitHeight: Math.min(460, layout.implicitHeight + layout.anchors.topMargin + layout.anchors.bottomMargin)
            color: Theme.base
            border.color: Theme.surface0
            border.width: 1
            radius: 18

            component HeaderButton: Controls.Button {
                id: button
                required property string glyph
                implicitWidth: 31
                implicitHeight: 31
                padding: 0

                HoverHandler { cursorShape: Qt.PointingHandCursor }

                contentItem: Text {
                    text: button.glyph
                    font.family: "MonaspiceKr Nerd Font"
                    font.pixelSize: 18
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: button.hovered ? Theme.red : Theme.subtext1
                }

                background: Rectangle {
                    radius: 8
                    color: button.hovered ? Qt.alpha(Theme.red, 0.14)
                            : button.flat ? "transparent" : Qt.alpha(Theme.text, 0.06)
                }
            }

            ColumnLayout {
                id: layout
                anchors.fill: parent
                anchors.margins: 15
                anchors.topMargin: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    spacing: 8

                    Text {
                        text: "󰂜"
                        color: Theme.mauve
                        font.family: "MonaspiceKr Nerd Font"
                        font.pixelSize: 20
                    }

                    Text {
                        text: "Уведомления"
                        color: Theme.text
                        font.pixelSize: 18
                        font.bold: true
                    }

                    Rectangle {
                        visible: root.historyCount > 0
                        implicitHeight: 23
                        implicitWidth: Math.max(implicitHeight, countLabel.implicitWidth + 10)
                        radius: height / 2
                        color: Qt.alpha(Theme.mauve, 0.14)

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: root.historyCount
                            color: Theme.mauve
                            font.pixelSize: 13
                            font.bold: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    HeaderButton {
                        visible: root.history.length > 0
                        glyph: "󰩺"
                        text: "Очистить уведомления"
                        onClicked: root.clearHistory()
                    }

                    HeaderButton {
                        glyph: "󰅖"
                        flat: true
                        text: "Закрыть"
                        onClicked: root.closeCenter()
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    active: root.pomodoroPending
                    visible: active
                    sourceComponent: pomodoroPrompt
                }

                ListView {
                    id: historyList
                    visible: historyList.count > 0
                    implicitHeight: contentHeight
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: Array.from(Groups.groups(root.history).values()).reverse()
                    spacing: 8
                    clip: true

                    delegate: NotificationCard {
                        required property var modelData
                        readonly property var latest: modelData[modelData.length - 1]
                        readonly property var source: root.tracked.find(n => n.id === latest.id)

                        width: historyList.width
                        desktopEntry: latest.desktopEntry || ""
                        appName: latest.appName
                        appIcon: latest.appIcon
                        notificationImage: latest.image
                        summary: latest.summary
                        body: latest.body
                        chat: Groups.chatKey(latest) ? modelData : []
                        accentOverride: latest.accentOverride
                        illustration: latest.illustration
                        timestamp: latest.timestamp
                        urgency: latest.urgency
                        interactive: isT3 || !!root.defaultAction(source) || chat.length > 3
                        clickAction: function() {
                            if (isT3 || root.defaultAction(source)) root.activate(source, modelData)
                            else expanded = !expanded
                        }
                        closeAction: function() { root.removeHistory(modelData) }
                    }
                }

                Rectangle {
                    visible: root.historyCount === 0
                    Layout.fillWidth: true
                    implicitHeight: 84
                    radius: 13
                    color: Qt.alpha(Theme.text, 0.04)

                    Text {
                        anchors.centerIn: parent
                        text: "Нет уведомлений"
                        color: Theme.subtext1
                        font.pixelSize: 16
                    }
                }
            }
        }
    }
}
