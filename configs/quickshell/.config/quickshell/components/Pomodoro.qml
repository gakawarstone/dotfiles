import Quickshell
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
        readonly property string modeIcon: mode === "work" ? "󱎫" : "󱐌"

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
            timeLeft = mode === "rest" ? restTime : workTime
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

        Text {
            text: pomoState ? pomoState.modeIcon : ""
            font.pixelSize: 18
            color: {
                if (!pomoState || !pomoState.isRunning) return Theme.peach // Peach when paused
                return pomoState.mode === "work" ? Theme.red : Theme.green
            }
            font.family: "MonaspiceKr Nerd Font"
        }

        Text {
            property int minutes: pomoState ? Math.floor(pomoState.timeLeft / 60) : 0
            property int seconds: pomoState ? pomoState.timeLeft % 60 : 0
            text: minutes.toString().padStart(2, '0') + ":" + seconds.toString().padStart(2, '0')
            color: Theme.text
            font.pixelSize: 14
            font.family: "MonaspiceKr Nerd Font"
        }
    }
}
