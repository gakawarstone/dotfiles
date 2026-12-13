pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import QtQuick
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
            ? Qt.tint(color, "#80ffffff").toString() : ""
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

    PopupWindow {
        id: centerWindow
        visible: root.centerOpen && root.activeAnchor !== null
        color: "transparent"
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight

        anchor {
            item: root.activeAnchor
        }

        relativeX: root.activeAnchor ? root.activeAnchor.width - implicitWidth : 0
        relativeY: root.activeAnchor ? root.activeAnchor.height + 5 : 0

        onVisibleChanged: {
            if (!visible) root.centerOpen = false
        }

        Rectangle {
            id: content
            implicitWidth: 400
            implicitHeight: 460
            color: Theme.base
            border.color: Theme.surface0
            border.width: 1
            radius: 18

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 15
                spacing: 15

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Уведомления"
                        color: Theme.text
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        visible: root.history.length > 0
                        text: "Очистить"
                        color: clearMouse.containsMouse ? Theme.red : Theme.overlay1
                        font.pixelSize: 13

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearHistory()
                        }
                    }

                    Text {
                        text: "󰅖"
                        color: centerCloseMouse.containsMouse ? Theme.red : Theme.overlay1
                        font.family: "MonaspiceKr Nerd Font"
                        font.pixelSize: 15

                        MouseArea {
                            id: centerCloseMouse
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeCenter()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.surface0
                }

                Loader {
                    Layout.fillWidth: true
                    active: root.pomodoroPending
                    visible: active
                    sourceComponent: pomodoroPrompt
                }

                ListView {
                    id: historyList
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

                    Text {
                        anchors.centerIn: parent
                        visible: root.historyCount === 0
                        text: "󰂜\nНет уведомлений"
                        color: Theme.overlay0
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "MonaspiceKr Nerd Font"
                        font.pixelSize: 14
                        lineHeight: 1.6
                    }
                }
            }
        }
    }
}
