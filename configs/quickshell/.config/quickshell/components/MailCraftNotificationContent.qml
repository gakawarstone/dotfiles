pragma ComponentBehavior: Bound
import Quickshell
import QtQuick

Item {
    id: root

    required property string summary
    required property string body
    required property string timestamp
    required property bool hovered

    SystemClock {
        id: clock
        precision: SystemClock.Hours
    }

    // History follows the current sky, while the timestamp stays at delivery time.
    property int hour: clock.hours
    readonly property bool moon: hour >= 18 || hour < 6
    readonly property var sky: {
        if (hour < 6 || hour >= 22)
            return { left: "#181f3e", right: "#364e96", glow: "#96caff", clouds: "#92b9f4" }
        if (hour < 10)
            return { left: "#39345e", right: "#d27b82", glow: "#ffcb81", clouds: "#ffcebd" }
        if (hour < 18)
            return { left: "#143e65", right: "#419ede", glow: "#fff2a1", clouds: "#d5f6ff" }
        return { left: "#2b2250", right: "#805394", glow: "#ff9f91", clouds: "#e5b3e4" }
    }
    readonly property bool animate: visible && !!Window.window?.visible
    implicitHeight: Math.max(96, content.implicitHeight + 26)
    onSkyChanged: skyCanvas.requestPaint()

    // Only the envelope and its trails move. Paint the sky once per size or palette.
    Canvas {
        id: skyCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.beginPath()
            ctx.roundedRect(0, 0, width, height, 17, 17)
            ctx.clip()
            const sky = root.sky
            const background = ctx.createLinearGradient(0, 0, width, height)
            background.addColorStop(0, sky.left)
            background.addColorStop(0.52, Qt.tint(sky.left, Qt.alpha(sky.right, 0.25)))
            background.addColorStop(1, sky.right)
            ctx.fillStyle = background
            ctx.fillRect(0, 0, width, height)

            ctx.translate(width - 215, height - 96)
            const glow = ctx.createRadialGradient(131, 41, 0, 131, 41, 94)
            glow.addColorStop(0, Qt.alpha(sky.glow, 0.85))
            glow.addColorStop(1, Qt.alpha(sky.glow, 0))
            ctx.fillStyle = glow
            ctx.fillRect(37, -53, 188, 188)

            function disc(x, y, radius, color) {
                ctx.fillStyle = color
                ctx.beginPath()
                ctx.arc(x, y, radius, 0, Math.PI * 2)
                ctx.fill()
            }

            if (root.moon) {
                for (let i = 1; i <= 42; ++i)
                    disc(87 + i * 53 % 125, i * 37 % 86, 0.4 + (i % 3) * 0.25, "#b0eff8ff")
                for (const [x, y] of [[96, 21], [95, 55], [188, 33], [87, 78]]) {
                    ctx.fillStyle = "#fff4db"
                    ctx.beginPath()
                    ctx.moveTo(x, y - 5)
                    ctx.quadraticCurveTo(x, y, x + 4, y)
                    ctx.quadraticCurveTo(x, y, x, y + 5)
                    ctx.quadraticCurveTo(x, y, x - 4, y)
                    ctx.quadraticCurveTo(x, y, x, y - 5)
                    ctx.fill()
                }
                disc(131, 39, 29, "#40d0edff")
                disc(131, 39, 26, "#e6f4ff")
                disc(122, 27, 4, "#c8dff7")
                disc(114, 39, 2, "#c8dff7")
                disc(127, 49, 6, "#c8dff7")
            } else {
                const y = root.hour < 10 ? 52 : 33
                disc(131, y, 35, "#40fff6bd")
                disc(131, y, 29, "#70ffdc80")
                disc(131, y, 24, "#fff3b8")
            }

            function clouds(x, y, color) {
                ctx.fillStyle = color
                ctx.beginPath()
                ctx.moveTo(x, y)
                ctx.quadraticCurveTo(x + 12, y - 20, x + 34, y - 13)
                ctx.quadraticCurveTo(x + 49, y - 37, x + 71, y - 25)
                ctx.quadraticCurveTo(x + 91, y - 56, x + 122, y - 42)
                ctx.lineTo(220, y - 42)
                ctx.lineTo(220, 100)
                ctx.lineTo(x, 100)
                ctx.fill()
            }
            clouds(97, 91, Qt.alpha(sky.clouds, 0.43))
            clouds(71, 107, Qt.alpha(sky.clouds, 0.65))
            clouds(110, 120, Qt.lighter(sky.clouds, 1.08))
        }
    }

    Item {
        x: root.width - 90
        y: root.height - 70
        width: 52
        height: 39
        rotation: -13

        Repeater {
            model: [87, 62, 102, 74]

            Rectangle {
                id: streak
                required property int index
                required property int modelData
                anchors.right: parent.left
                anchors.rightMargin: -8
                y: 7 + index * 7
                readonly property real length: message.lineCount > 1 ? modelData * 0.53 : modelData
                readonly property int durationMs: 540 + index * 90
                width: length
                height: index % 2 ? 2 : 1.5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#00b9eaff" }
                    GradientStop { position: 0.47; color: "#bcdef5ff" }
                    GradientStop { position: 1; color: "#fff5ca" }
                }
                SequentialAnimation on width {
                    running: root.animate
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: streak.length
                        to: streak.length * 0.62
                        duration: streak.durationMs
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: streak.length * 0.62
                        to: streak.length
                        duration: streak.durationMs
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }

        Image {
            source: "../artwork/notifications/mailcraft.svg"
            width: parent.width
            height: parent.height
            sourceSize: Qt.size(104, 78)
            SequentialAnimation on x {
                running: root.animate
                loops: Animation.Infinite
                NumberAnimation { from: -5; to: 5; duration: 1500; easing.type: Easing.InOutSine }
                NumberAnimation { from: 5; to: -5; duration: 1500; easing.type: Easing.InOutSine }
            }
        }
    }

    Column {
        id: content
        anchors.left: parent.left
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.rightMargin: 130
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Text {
            width: parent.width
            text: root.summary
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: "#f5f7ff"
            font.pixelSize: 17
            font.bold: true
        }

        Text {
            width: parent.width
            id: message
            visible: text.length > 0
            text: root.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: "#e2edff"
            font.pixelSize: 15
        }

        Text {
            text: "◷  " + root.timestamp
            color: "#c5e1ff"
            font.pixelSize: 12
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 17
        color: root.hovered ? "#12ffffff" : "transparent"
        border.color: "#42b1caff"
    }
}
