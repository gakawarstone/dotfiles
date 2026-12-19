pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Layouts
import "NotificationGroups.js" as Groups

Rectangle {
    id: root

    property string desktopEntry: ""
    property string appName: ""
    property string appIcon: ""
    property string notificationImage: ""
    property string summary: ""
    property string body: ""
    property var chat: []
    property bool expanded: false
    readonly property var messages: chat.length ? (expanded ? chat : chat.slice(-3)).map(n => n.body) : [body]
    readonly property bool isMailCraft: Groups.isMailCraft(root)
    readonly property bool isDiscord: Groups.isDiscord(root)
    readonly property bool isZamay: !isDiscord && chat.length > 0 && Groups.isZamay(summary)
    readonly property bool isGkbot: !isDiscord && chat.length > 0 && /^gkbot$/i.test(summary.trim())
    readonly property bool isPs5: appName === "PS5 Pro" && accentOverride !== ""
    property string accentOverride: ""
    property string illustration: ""
    property string actionLabel: ""
    property string timestamp: ""
    property int urgency: 1
    property var closeAction
    property var clickAction: closeAction
    property bool interactive: true

    readonly property bool isT3: Groups.isT3(root)
    readonly property color ink: "#1e1e2e"
    readonly property color fill: accentOverride ? accentOverride
        : urgency === 2 ? "#f7abc0" : urgency === 0 ? "#d0d5e6" : "#a9caff"

    implicitHeight: custom.active ? custom.implicitHeight : Math.max(72, content.implicitHeight + 28)
    color: custom.active ? "transparent" : mouseArea.containsMouse ? Qt.lighter(fill, 1.04) : fill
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
        acceptedButtons: root.chat.length > 3 ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) root.expanded = !root.expanded
            else if (root.clickAction) root.clickAction()
        }
    }

    Loader {
        id: custom
        active: root.isMailCraft || root.isDiscord || root.isT3 || root.isZamay || root.isGkbot || root.isPs5
        width: parent.width
        sourceComponent: root.isMailCraft ? mailCraft
            : root.isDiscord ? discord : root.isPs5 ? ps5 : root.isZamay ? poster : root.isGkbot ? gkbot : t3
    }

    Component {
        id: mailCraft
        MailCraftNotificationContent {
            summary: root.summary
            body: root.body
            timestamp: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
            hovered: mouseArea.containsMouse
        }
    }

    Component {
        id: discord
        DiscordNotificationContent {
            summary: root.summary
            avatar: artwork.icon
            messages: root.messages
            count: root.chat.length
            expanded: root.expanded
            timestamp: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
            hovered: mouseArea.containsMouse
        }
    }

    Component {
        id: gkbot
        GkbotNotificationContent {
            messages: root.messages
            count: root.chat.length
            expanded: root.expanded
            timestamp: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
            hovered: mouseArea.containsMouse
        }
    }

    Component {
        id: ps5
        Ps5NotificationContent {
            accent: root.fill
            status: root.body
            timestamp: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
            hovered: mouseArea.containsMouse
        }
    }

    Component {
        id: poster
        ZamayNotificationContent {
            messages: root.messages
            count: root.chat.length
            expanded: root.expanded
            timestamp: root.timestamp || Qt.formatTime(new Date(), "HH:mm")
            hovered: mouseArea.containsMouse
        }
    }

    Component {
        id: t3
        T3NotificationContent {
            summary: root.summary
            body: root.body
            timestamp: root.timestamp
            hovered: mouseArea.containsMouse
        }
    }

    ColumnLayout {
        id: content
        visible: !custom.active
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
                text: root.chat.length > 1 ? "× " + root.chat.length : root.appName
                textFormat: Text.PlainText
                color: Qt.alpha(root.ink, 0.75)
                elide: Text.ElideRight
                font.pixelSize: 12
            }
        }

        Repeater {
            model: custom.active ? [] : root.messages
            delegate: Text {
                required property string modelData
                visible: text.length > 0
                text: modelData
                textFormat: Text.PlainText
                color: Qt.alpha(root.ink, 0.85)
                wrapMode: Text.Wrap
                maximumLineCount: root.chat.length > 1 && !root.expanded ? 2 : 4
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.pixelSize: 15
            }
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
        visible: !custom.active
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
            source: custom.active ? "" : artwork.icon
            fillMode: Image.PreserveAspectFit
        }

        Image {
            anchors.fill: parent
            source: custom.active || image.status === Image.Ready ? ""
                : "../artwork/notifications/" + (artwork.drawing || "bell") + ".svg"
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectFit
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 4
        anchors.topMargin: root.isDiscord ? 12 : root.isT3 ? 10 : root.isPs5 ? 7 : 4
        readonly property color closeColor: root.isMailCraft ? "#f5f7ff"
            : root.isDiscord ? "#b8bacc" : root.isT3 ? "#e8ddff" : root.isPs5 ? "#a2a9c5" : root.ink
        visible: !!root.closeAction
        width: 26
        height: 26
        radius: 13
        color: closeMouse.containsMouse ? Qt.alpha(closeColor, 0.12) : "transparent"

        Text {
            anchors.centerIn: parent
            text: "×"
            color: Qt.alpha(parent.closeColor, 0.75)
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
