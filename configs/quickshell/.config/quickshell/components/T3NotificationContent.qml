import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property string summary
    required property string body
    required property string timestamp
    required property string icon
    required property bool hovered

    // T3 puts the event in the summary and the thread title in the body.
    readonly property var status: {
        switch (summary.trim()) {
        case "Thread completed": case "Тред завершён": return { label: "✓  Готово", color: "#a6f1cf" }
        case "Thread failed": case "Ошибка в треде": return { label: "Ошибка", color: "#ffafc0" }
        case "Approval needed": case "Нужно подтверждение": return { label: "Нужно одобрение" }
        case "Input needed": case "Нужен ввод": return { label: "Нужен ответ" }
        case "Usage limit reached": case "Достигнут лимит использования": return { label: "Лимит исчерпан" }
        case "Guest request": case "Запрос гостя": return { label: "Запрос гостя" }
        default: return null
        }
    }
    readonly property color ink: "#221e40"

    implicitHeight: content.implicitHeight + 26
    radius: 17
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: root.hovered ? "#d0dbff" : "#c0ceff" }
        GradientStop { position: 1; color: root.hovered ? "#e9d8ff" : "#dcc4ff" }
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 19
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 6
                color: logo.status === Image.Ready ? "transparent" : root.ink

                Image {
                    id: logo
                    anchors.fill: parent
                    source: root.icon
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    anchors.centerIn: parent
                    visible: logo.status !== Image.Ready
                    text: "T3"
                    color: "#e5dcff"
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            Text {
                text: "T3 Code"
                font.pixelSize: 14
                font.bold: true
                color: root.ink
            }

            Text {
                text: root.timestamp
                visible: text.length > 0
                font.pixelSize: 12
                color: Qt.alpha(root.ink, 0.72)
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                visible: !!root.status
                color: root.ink
                radius: 12
                implicitHeight: 24
                implicitWidth: badge.implicitWidth + 20

                Text {
                    id: badge
                    anchors.centerIn: parent
                    text: root.status?.label ?? ""
                    color: root.status?.color ?? "#ffe1aa"
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.status ? root.body : root.summary || root.body
            textFormat: Text.PlainText
            color: root.ink
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: 17
            font.bold: true
        }

        Text {
            Layout.fillWidth: true
            visible: !root.status && !!root.summary && !!root.body
            text: root.body
            textFormat: Text.PlainText
            color: Qt.alpha(root.ink, 0.85)
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            font.pixelSize: 15
        }
    }
}
