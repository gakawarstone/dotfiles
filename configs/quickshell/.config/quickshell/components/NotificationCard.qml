pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property string appName: ""
    property string appIcon: ""
    property string notificationImage: ""
    property string summary: ""
    property string body: ""
    property string accentOverride: ""
    property string illustration: ""
    property string actionLabel: ""
    property string timestamp: ""
    property int urgency: 1
    property var closeAction
    property var clickAction: closeAction
    property bool interactive: true

    readonly property bool isT3: /^(?:com\.t3tools\.)?t3[ -]?code(?:[ -]\(?nightly\)?)?$/i.test(appName.trim())
    readonly property color ink: "#1e1e2e"
    readonly property color fill: accentOverride ? accentOverride
        : urgency === 2 ? "#f7abc0" : urgency === 0 ? "#d0d5e6" : "#a9caff"

    implicitHeight: isT3 ? t3.implicitHeight : Math.max(72, content.implicitHeight + 28)
    color: isT3 ? "transparent" : mouseArea.containsMouse ? Qt.lighter(fill, 1.04) : fill
    radius: 17

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.clickAction) root.clickAction()
    }

    Loader {
        id: t3
        active: root.isT3
        width: parent.width
        sourceComponent: T3NotificationContent {
            summary: root.summary
            body: root.body
            timestamp: root.timestamp
            icon: artwork.icon
            hovered: mouseArea.containsMouse
        }
    }

    ColumnLayout {
        id: content
        visible: !root.isT3
        anchors.left: parent.left
        anchors.leftMargin: 17
        anchors.right: artwork.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Row {
            Layout.fillWidth: true
            spacing: 8

            Text {
                width: Math.min(implicitWidth, content.width - (sourceLabel.visible ? sourceLabel.width + 8 : 0))
                text: root.summary || root.appName || "Notification"
                textFormat: Text.PlainText
                color: root.ink
                elide: Text.ElideRight
                font.pixelSize: 17
                font.bold: true
            }

            Text {
                id: sourceLabel
                visible: root.appName !== "" && root.summary !== "" && root.appName !== root.summary
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, content.width * 0.35)
                text: root.appName
                textFormat: Text.PlainText
                color: Qt.alpha(root.ink, 0.75)
                elide: Text.ElideRight
                font.pixelSize: 12
            }
        }

        Text {
            visible: root.body.length > 0
            text: root.body
            textFormat: Text.PlainText
            color: Qt.alpha(root.ink, 0.85)
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            Layout.fillWidth: true
            font.pixelSize: 15
        }

        Rectangle {
            visible: root.actionLabel.length > 0
            Layout.topMargin: 5
            implicitWidth: action.implicitWidth + 24
            implicitHeight: action.implicitHeight + 12
            color: root.ink
            radius: 8

            Text {
                id: action
                anchors.centerIn: parent
                text: "▶  " + root.actionLabel
                color: root.fill
                font.pixelSize: 13
                font.bold: true
            }
        }

        Text {
            visible: root.timestamp.length > 0
            text: root.timestamp
            color: Qt.alpha(root.ink, 0.75)
            font.pixelSize: 12
        }
    }

    Item {
        id: artwork
        visible: !root.isT3
        anchors.right: parent.right
        anchors.rightMargin: 21
        anchors.verticalCenter: parent.verticalCenter
        width: 68
        height: 62

        readonly property string drawing: root.illustration || (root.appName.toLowerCase().startsWith("telegram") ? "plane" : "")
        readonly property string icon: {
            if (root.notificationImage) return root.notificationImage
            if (drawing || !root.appIcon) return ""
            if (root.appIcon.startsWith("file://") || root.appIcon.startsWith("/")) return root.appIcon
            return Quickshell.iconPath(root.appIcon, true)
        }

        Image {
            id: image
            anchors.centerIn: parent
            width: 44
            height: 44
            source: root.isT3 ? "" : artwork.icon
            fillMode: Image.PreserveAspectFit
        }

        Image {
            anchors.fill: parent
            source: root.isT3 || image.status === Image.Ready ? ""
                : "../artwork/notifications/" + (artwork.drawing || "bell") + ".svg"
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectFit
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 4
        anchors.topMargin: root.isT3 ? 12 : 4
        visible: !!root.closeAction
        width: 26
        height: 26
        radius: 13
        color: closeMouse.containsMouse ? Qt.alpha(root.ink, 0.12) : "transparent"

        Text {
            anchors.centerIn: parent
            text: "×"
            color: Qt.alpha(root.ink, 0.75)
            font.pixelSize: 17
        }

        MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeAction()
        }
    }
}
