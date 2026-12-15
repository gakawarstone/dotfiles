import QtQuick
import QtQuick.Layouts

Item {
    id: root

    required property string summary
    required property string body
    required property string timestamp
    required property bool hovered

    // T3 puts the event in the summary and the thread title in the body.
    readonly property var status: {
        switch (summary.trim()) {
        case "Thread completed": case "Тред завершён": return { label: "Готово", symbol: "✓", color: "#d3baff" }
        case "Thread failed": case "Ошибка в треде": return { label: "Ошибка", symbol: "!", color: "#ffacc4" }
        case "Approval needed": case "Нужно подтверждение": return { label: "Одобрение", symbol: "!", color: "#ffdaaa" }
        case "Input needed": case "Нужен ввод": return { label: "Вопрос", symbol: "?", color: "#b6d6ff" }
        case "Usage limit reached": case "Достигнут лимит использования": return { label: "Лимит исчерпан", symbol: "!", color: "#ffdaaa" }
        case "Guest request": case "Запрос гостя": return { label: "Запрос гостя", symbol: "?", color: "#b6d6ff" }
        default: return null
        }
    }
    readonly property int stubWidth: status ? 86 : 0

    implicitHeight: Math.max(80, content.implicitHeight + 34, stub.implicitHeight + 12)
    onStubWidthChanged: ticket.requestPaint()
    onHoveredChanged: ticket.requestPaint()

    Canvas {
        id: ticket
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            const w = width, h = height, x = root.stubWidth
            ctx.reset()
            const fill = ctx.createLinearGradient(0, 0, w, h)
            fill.addColorStop(0, "#352b58")
            fill.addColorStop(0.32, "#31274f")
            fill.addColorStop(1, "#473475")
            ctx.fillStyle = fill
            ctx.fillRect(0, 0, w, h)

            if (x) {
                ctx.fillStyle = "#15c9b0ff"
                ctx.fillRect(0, 0, x, h)
                ctx.fillStyle = "#55e2d4ff"
                for (let y = 9; y < h - 7; y += 6)
                    ctx.fillRect(x - 1, y, 1, 3)
            }
            if (root.hovered) {
                ctx.fillStyle = "#12ffffff"
                ctx.fillRect(0, 0, w, h)
            }

            // Keep the waves in the bottom margin even for multi-line titles.
            ctx.save()
            ctx.translate(w - 260, h - 50)
            ctx.scale(260 / 360, 0.5)
            const glow = ctx.createRadialGradient(270, 125, 0, 270, 125, 105)
            glow.addColorStop(0, "#8363cf")
            glow.addColorStop(1, "#008363cf")
            ctx.fillStyle = glow
            ctx.fillRect(0, 0, 360, 100)
            ctx.lineWidth = 1
            const waves = ctx.createLinearGradient(0, 0, 360, 0)
            waves.addColorStop(0.78, "#e7d4ff")
            waves.addColorStop(0.96, "#00e7d4ff")
            ctx.strokeStyle = waves
            for (let i = 0; i < 26; i++) {
                ctx.globalAlpha = 0.5 - i * 0.014
                ctx.beginPath()
                ctx.moveTo(85, 115 + i * 1.1)
                ctx.bezierCurveTo(195, 117 - i * 3.1, 237, 23 + i * 4.6, 292, 69 + i * 1.8)
                ctx.bezierCurveTo(347, 115 - i, 357, 10 + i * 4.6, 399, 4 + i * 2.7)
                ctx.stroke()
            }
            ctx.restore()

            // Mask the finished artwork once so overlapping layers share the same edge.
            ctx.beginPath()
            ctx.roundedRect(0, 0, w, h, 16, 16)
            ctx.strokeStyle = "#36dccaff"
            ctx.lineWidth = 2
            ctx.stroke()
            ctx.globalCompositeOperation = "destination-out"
            ctx.fillStyle = "black"
            ctx.fillRule = Qt.OddEvenFill
            ctx.rect(0, 0, w, h)
            ctx.fill()
            if (x) {
                for (const y of [0, h]) {
                    ctx.beginPath()
                    ctx.arc(x, y, 5, 0, 2 * Math.PI)
                    ctx.fill()
                }
            }
        }
    }

    Column {
        id: stub
        visible: !!root.status
        width: root.stubWidth
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 26
            height: 26
            radius: 13
            color: root.status?.color ?? "transparent"

            Text {
                anchors.centerIn: parent
                text: root.status?.symbol ?? ""
                color: "#32284e"
                font.pixelSize: 17
                font.bold: true
            }
        }

        Text {
            width: Math.max(0, parent.width - 8)
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.status?.label ?? ""
            color: "#eee6ff"
            font.pixelSize: 12
            font.bold: true
        }
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.leftMargin: root.stubWidth + 15
        anchors.right: parent.right
        anchors.rightMargin: 15
        anchors.top: parent.top
        anchors.topMargin: 15
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 19
            spacing: 8

            Text {
                text: "T3 Code"
                font.pixelSize: 13
                font.bold: true
                color: "#e8ddff"
            }

            Text {
                text: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
                font.pixelSize: 12
                color: "#ccc3e6"
            }

            Item { Layout.fillWidth: true }
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.status ? root.body : root.summary || root.body
            textFormat: Text.PlainText
            color: "#fcfaff"
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: 15
            font.letterSpacing: -0.35
            font.bold: true
        }

        Text {
            Layout.fillWidth: true
            visible: !root.status && !!root.summary && !!root.body
            text: root.body
            textFormat: Text.PlainText
            color: "#e8ddff"
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: 15
        }
    }
}
