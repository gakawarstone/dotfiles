import QtQuick
import QtQuick.Layouts
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

    property var pomoState

    // This is the shared logic that will be instantiated in shell.qml
    component TimerLogic : Item {
        id: timerState

        property int workTime: 15 * 60
        property int restTime: 15 * 60
        property int timeLeft: workTime
        property bool isRunning: false
        property bool waitingForStart: false
        property string mode: "work"
        readonly property int duration: mode === "work" ? workTime : restTime
        readonly property real remaining: duration > 0 ? Math.min(1, Math.max(0, timeLeft / duration)) : 0

        signal startPromptRequested()

        function toggle() {
            if (waitingForStart) startPromptRequested()
            else isRunning = !isRunning
        }

        function reset() {
            isRunning = false
            waitingForStart = false
            mode = "work"
            timeLeft = workTime
        }

        function finish() {
            isRunning = false
            mode = mode === "work" ? "rest" : "work"
            timeLeft = duration
            waitingForStart = true
        }

        function startNext() {
            if (!waitingForStart) return
            waitingForStart = false
            isRunning = true
        }

        Timer {
            interval: 1000
            running: timerState.isRunning
            repeat: true
            onTriggered: {
                timerState.timeLeft--
                if (timerState.timeLeft <= 0) timerState.finish()
            }
        }
    }

    onClicked: (mouse) => {
        if (!pomoState) return;
        if (mouse.button === Qt.LeftButton) {
            pomoState.toggle()
        } else if (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton) {
            pomoState.reset()
        }
    }

    RowLayout {
        id: layout
        anchors.fill: parent
        spacing: 8

        Canvas {
            implicitWidth: 18
            implicitHeight: 18
            readonly property real fraction: root.pomoState?.remaining ?? 0
            readonly property color track: Theme.surface1
            readonly property color accent: !root.pomoState?.isRunning ? Theme.peach
                : root.pomoState.mode === "work" ? Theme.red : Theme.green

            onFractionChanged: requestPaint()
            onTrackChanged: requestPaint()
            onAccentChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                const start = -Math.PI / 2
                ctx.clearRect(0, 0, width, height)
                ctx.lineWidth = 2.4
                ctx.strokeStyle = track
                ctx.beginPath()
                ctx.arc(9, 9, 7, 0, 2 * Math.PI)
                ctx.stroke()

                ctx.strokeStyle = accent
                ctx.beginPath()
                ctx.arc(9, 9, 7, start, start + fraction * 2 * Math.PI)
                ctx.stroke()

                ctx.fillStyle = accent
                ctx.beginPath()
                ctx.arc(9, 9, 1.6, 0, 2 * Math.PI)
                ctx.fill()
            }
        }

        Text {
            property int minutes: pomoState ? Math.floor(pomoState.timeLeft / 60) : 0
            property int seconds: pomoState ? pomoState.timeLeft % 60 : 0
            text: minutes.toString().padStart(2, '0') + ":" + seconds.toString().padStart(2, '0')
            color: Theme.text
            font.pixelSize: 15
            font.weight: Font.DemiBold
            font.family: "MonaspiceKr Nerd Font"
        }
    }
}
