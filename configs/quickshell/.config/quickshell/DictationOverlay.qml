import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "."

// The popup of packages/dictate, which writes its state to the socket (see overlay.blood there).
// Sizes, colors and animations follow the overlay of Handy 0.10.3.
Scope {
    id: root
    required property bool active

    // recording, transcribing, silence, error, or empty while hidden.
    property string mode: ""
    // The connection of the running recording. The popup hides when it closes.
    property var session: null
    property bool ready: false
    property var levels: Array(9).fill(0)
    property string failure: ""

    readonly property bool working: mode === "transcribing"
    readonly property bool notice: mode === "silence" || mode === "error"

    function receive(connection: var, line: string) {
        const space = line.indexOf(" ")
        const word = space < 0 ? line : line.slice(0, space)
        if (word === "recording") {
            session = connection
            ready = false
            levels = Array(9).fill(0)
            window.screen = Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
                ?? Quickshell.screens[0]
            mode = word
        } else if (word === "level") {
            const values = line.split(" ").slice(1).map(Number)
            if (values.length !== 9 || !values.every(Number.isFinite)) return
            ready = true
            levels = levels.map((old, index) => old * 0.6 + values[index] / 100 * 0.4)
        } else if (word === "transcribing" || word === "silence") {
            mode = word
        } else if (word === "error") {
            // A failure outside of a recording has no monitor yet.
            if (!window.screen) window.screen = Quickshell.screens[0]
            failure = line.slice(space + 1)
            mode = word
        }
        if (notice) noticeTimer.restart()
    }

    function disconnected(connection: var) {
        if (connection !== session) return
        session = null
        if (!notice) mode = ""
    }

    Timer {
        id: noticeTimer
        interval: 4000
        onTriggered: if (root.notice) root.mode = ""
    }

    SocketServer {
        active: root.active
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/dictate-overlay.sock"
        handler: Socket {
            id: connection
            parser: SplitParser { onRead: line => root.receive(connection, line) }
            onConnectedChanged: if (!connected) root.disconnected(connection)
        }
    }

    PanelWindow {
        id: window
        visible: root.mode !== "" || card.opacity > 0
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "quickshell-dictation"
        anchors.bottom: true
        margins.bottom: 40
        implicitWidth: 400
        implicitHeight: 160
        // The rest of the window lets clicks through.
        mask: Region { item: card }

        Rectangle {
            id: card

            // What fades out is the last state, not an empty card.
            property string shown: ""
            readonly property bool working: shown === "transcribing"
            readonly property bool failed: shown === "error"
            readonly property bool silent: shown === "silence"

            Connections {
                target: root
                function onModeChanged() { if (root.mode) card.shown = root.mode }
            }

            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: failed ? 392 : silent ? noticeRow.width + 26 : working ? 216 : 172
            height: (failed ? detail.height + 12 : 0) + 42
            radius: failed ? 16 : 21
            clip: true
            color: Theme.base
            border.color: Qt.tint(Theme.base, Qt.alpha(Theme.overlay1, 0.4))
            opacity: root.mode ? 1 : 0

            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
            Behavior on width {
                enabled: card.opacity > 0
                NumberAnimation { duration: 460; easing.type: Easing.OutQuint }
            }

            component Label: Text {
                color: Theme.subtext0
                font.pixelSize: 12
                textFormat: Text.PlainText
            }

            Label {
                id: detail
                visible: card.failed
                x: 14
                y: 12
                width: 392 - 28
                text: root.failure
                font.pixelSize: 13
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
            }

            Item {
                id: row
                anchors.bottom: parent.bottom
                width: parent.width
                height: 42

                Row {
                    id: noticeRow
                    visible: card.failed || card.silent
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        width: 16
                        height: 16
                        radius: 8
                        color: card.failed ? Theme.red : Theme.yellow

                        Text {
                            anchors.centerIn: parent
                            text: "!"
                            color: Theme.base
                            font.pixelSize: 12
                            font.weight: Font.Black
                        }
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.failed ? "Dictation failed" : "No speech recognized"
                        color: Theme.text
                    }
                }

                Rectangle {
                    id: dot
                    visible: !card.working && !noticeRow.visible
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: root.ready ? Theme.mauve : Theme.subtext0
                    opacity: root.ready ? 1 : 0.45

                    Rectangle {
                        id: pulse
                        property real progress: 0
                        anchors.centerIn: parent
                        width: 7 + 14 * progress
                        height: width
                        radius: width / 2
                        color: Theme.mauve
                        opacity: 0.2 * (1 - progress)
                        visible: root.ready

                        NumberAnimation on progress {
                            running: dot.visible && window.visible && root.ready
                            loops: Animation.Infinite
                            from: 0
                            to: 1
                            duration: 1330
                        }
                    }
                }

                Row {
                    visible: dot.visible
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -4
                    spacing: 3

                    Repeater {
                        model: 9

                        Rectangle {
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            width: 4
                            // Until the microphone answers, the bars wait in grey.
                            height: root.ready ? 3 + Math.pow(root.levels[index], 0.7) * 15 : 6
                            radius: 2
                            color: root.ready ? Theme.mauve : Theme.subtext0
                            opacity: root.ready ? 1 : 0.35
                            Behavior on height { NumberAnimation { duration: 80 } }
                        }
                    }
                }

                Canvas {
                    id: spinner
                    visible: card.working
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    readonly property color track: Qt.alpha(Theme.overlay1, 0.2)
                    readonly property color arc: Theme.mauve
                    onTrackChanged: requestPaint()
                    onArcChanged: requestPaint()
                    onPaint: {
                        const context = getContext("2d")
                        context.reset()
                        context.lineWidth = 2
                        for (const [color, from, to] of [[track, 0, 2], [arc, 1.25, 1.75]]) {
                            context.beginPath()
                            context.strokeStyle = color
                            context.arc(6.5, 6.5, 5.5, from * Math.PI, to * Math.PI)
                            context.stroke()
                        }
                    }

                    RotationAnimation on rotation {
                        running: spinner.visible && window.visible
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 700
                    }
                }

                Label {
                    visible: card.working
                    anchors.centerIn: parent
                    text: "Transcribing..."
                }

                Rectangle {
                    visible: !noticeRow.visible
                    anchors.right: parent.right
                    anchors.rightMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    color: cancel.containsMouse ? Qt.alpha(Theme.mauve, 0.2) : Qt.alpha(Theme.overlay1, 0.1)
                    scale: cancel.pressed ? 0.95 : cancel.containsMouse ? 1.05 : 1

                    Repeater {
                        model: [45, -45]

                        Rectangle {
                            required property int modelData
                            anchors.centerIn: parent
                            width: 7.5
                            height: 1
                            radius: 0.5
                            rotation: modelData
                            antialiasing: true
                            color: cancel.containsMouse ? Theme.text : Theme.subtext0
                        }
                    }

                    MouseArea {
                        id: cancel
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: "Cancel dictation"
                        onClicked: Quickshell.execDetached(["dictate", "cancel"])
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.notice
                visible: enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: root.mode = ""
            }
        }
    }
}
