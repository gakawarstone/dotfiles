import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "."

Scope {
    id: root

    property bool open: false
    property string period: "day"
    property var report: ({ status: "no_data", apps: [], buckets: [] })
    property var selectedScreen: null
    property bool refreshPending: false
    readonly property string script: Quickshell.shellPath("scripts/screen-time.py")
    readonly property string fontName: "MonaspiceKr Nerd Font"
    readonly property var apps: report.apps || []
    readonly property var buckets: report.buckets || []
    readonly property real maxApp: Math.max(1, ...apps.map(row => Number(row.seconds) || 0))
    readonly property real maxBucket: Math.max(1, ...buckets.map(row => Number(row.seconds) || 0))
    readonly property var activeScreen: {
        const monitor = Hyprland.focusedMonitor
        for (let i = 0; monitor && i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === monitor.name)
                return Quickshell.screens[i]
        }
        return Quickshell.screens[0] ?? null
    }

    function duration(seconds) {
        const minutes = Math.round((Number(seconds) || 0) / 60)
        const hours = Math.floor(minutes / 60)
        return hours > 0 ? hours + "h " + (minutes % 60) + "m" : minutes + "m"
    }

    function refresh() {
        if (!open) return
        if (reportProcess.running) {
            refreshPending = true
            return
        }
        // Prefer the Blood program from packages/screen-time. It prints the same report.
        reportProcess.command = ["sh", "-c", 'command -v screen-time >/dev/null && exec screen-time "$2"; exec python3 "$1" "$2"',
            "sh", script, period]
        reportProcess.running = true
    }

    function show() {
        selectedScreen = activeScreen
        open = true
        refresh()
    }

    function hide() { open = false }

    function setPeriod(value) {
        if (period === value) return
        period = value
        refresh()
    }

    IpcHandler {
        target: "screen-time"
        function toggle() { root.open ? root.hide() : root.show() }
        function close() { root.hide() }
    }

    Timer {
        interval: 30000
        running: root.open
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: reportProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    if (data && typeof data === "object") root.report = data
                } catch (error) {
                    root.report = { status: "error", message: "Cannot read screen-time data", apps: [], buckets: [] }
                }
            }
        }
        onExited: code => {
            if (code !== 0 && root.report.status !== "error")
                root.report = { status: "error", message: "ActivityWatch is unavailable", apps: [], buckets: [] }
            if (root.refreshPending) {
                root.refreshPending = false
                root.refresh()
            }
        }
    }

    FloatingWindow {
        id: window
        screen: root.selectedScreen
        visible: root.open
        title: "Screen Time"
        color: Theme.base
        implicitWidth: 650
        implicitHeight: 670
        minimumSize: Qt.size(540, 490)
        onClosed: root.hide()

        Rectangle {
            anchors.fill: parent
            color: Theme.base

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14
                    Text {
                        text: "󰥔"
                        color: Theme.mauve
                        font.family: root.fontName
                        font.pixelSize: 27
                    }
                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: root.report.status === "ok" ? root.duration(root.report.total_seconds) : "—"
                            color: Theme.text
                            font.family: root.fontName
                            font.pixelSize: 38
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: root.period.charAt(0).toUpperCase() + root.period.slice(1) + " screen time"
                            color: Theme.subtext0
                            font.family: root.fontName
                            font.pixelSize: 12
                        }
                    }
                    Item { Layout.fillWidth: true }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    visible: root.report.status !== "ok"
                    text: root.report.message || "Waiting for ActivityWatch data"
                    color: Theme.yellow
                    font.family: root.fontName
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }

                Text {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    text: root.report.current_app ? "Now: " + root.report.current_app : "Active app: —"
                    textFormat: Text.PlainText
                    color: Theme.subtext0
                    elide: Text.ElideRight
                    font.family: root.fontName
                    font.pixelSize: 12
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 18
                    Layout.preferredHeight: 1
                    color: Theme.surface1
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 17
                    spacing: 6
                    Repeater {
                        model: [ { value: "day", label: "Day" }, { value: "week", label: "Week" }, { value: "month", label: "Month" }, { value: "year", label: "Year" } ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredWidth: 92
                            Layout.preferredHeight: 38
                            color: root.period === modelData.value ? Theme.surface1 : "transparent"
                            border.color: Theme.surface1
                            border.width: 1
                            radius: 4
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: Theme.text
                                font.family: root.fontName
                                font.pixelSize: 14
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setPeriod(modelData.value)
                            }
                        }
                    }
                    Item { Layout.fillWidth: true }
                }

                Text {
                    Layout.topMargin: 22
                    text: "ACTIVITY"
                    color: Theme.subtext0
                    font.family: root.fontName
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 155
                    Layout.topMargin: 8

                    Row {
                        id: chartRow
                        anchors.fill: parent
                        spacing: 2
                        Repeater {
                            model: root.buckets
                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: Math.max(1, (chartRow.width - chartRow.spacing * Math.max(0, root.buckets.length - 1)) / Math.max(1, root.buckets.length))
                                height: chartRow.height
                                Rectangle {
                                    anchors.bottom: label.top
                                    anchors.bottomMargin: 5
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(2, parent.width - 4)
                                    height: Math.max(2, (parent.height - 28) * (Number(modelData.seconds) || 0) / root.maxBucket)
                                    color: Theme.blue
                                    radius: 2
                                }
                                Text {
                                    id: label
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    visible: root.buckets.length <= 12 || index % (root.buckets.length > 24 ? 5 : 4) === 0
                                    color: Theme.overlay1
                                    font.family: root.fontName
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.buckets.length === 0
                        text: "No activity yet"
                        color: Theme.overlay1
                        font.family: root.fontName
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 18
                    Layout.preferredHeight: 1
                    color: Theme.surface1
                }

                Text {
                    Layout.topMargin: 17
                    text: "APPS"
                    color: Theme.subtext0
                    font.family: root.fontName
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 8
                    clip: true
                    spacing: 5
                    model: root.apps
                    delegate: Item {
                        required property var modelData
                        width: ListView.view.width
                        height: 32
                        RowLayout {
                            anchors.fill: parent
                            spacing: 12
                            Text {
                                Layout.preferredWidth: 165
                                text: modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.text
                                font.family: root.fontName
                                font.pixelSize: 12
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 5
                                color: Theme.surface1
                                radius: 2
                                Rectangle {
                                    width: parent.width * Math.min(1, Number(modelData.seconds) / root.maxApp)
                                    height: parent.height
                                    color: Theme.lavender
                                    radius: 2
                                }
                            }
                            Text {
                                Layout.preferredWidth: 75
                                horizontalAlignment: Text.AlignRight
                                text: root.duration(modelData.seconds)
                                color: Theme.subtext0
                                font.family: root.fontName
                                font.pixelSize: 12
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.apps.length === 0
                        text: "No app history yet"
                        color: Theme.overlay1
                        font.family: root.fontName
                        font.pixelSize: 12
                    }
                }
            }
        }

        Shortcut {
            sequence: "Escape"
            enabled: root.open
            onActivated: root.hide()
        }
    }
}
