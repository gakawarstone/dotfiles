import Quickshell
import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root

    property string appName: ""
    property string appIcon: ""
    property string notificationImage: ""
    property string summary: ""
    property string body: ""
    property string accentOverride: ""
    property string iconGlyph: ""
    property string actionLabel: ""
    property string timestamp: ""
    property int urgency: 1
    property var closeAction
    property var clickAction: closeAction
    property bool outlined: true
    property bool interactive: true

    readonly property color accentColor: accentOverride.length > 0 ? accentOverride
        : urgency === 2 ? Theme.red : (urgency === 0 ? Theme.overlay1 : Theme.mauve)

    implicitHeight: content.implicitHeight + 24
    color: interactive && mouseArea.containsMouse ? Theme.surface0 : (outlined ? Theme.base : "transparent")
    border.color: outlined ? accentColor : "transparent"
    border.width: outlined ? 1 : 0
    radius: outlined ? 8 : 4

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.clickAction) root.clickAction()
    }

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 12
        spacing: 12

        Item {
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            Layout.alignment: Qt.AlignTop
            clip: true

            Text {
                anchors.centerIn: parent
                visible: iconImage.status !== Image.Ready
                text: root.iconGlyph || "󰂚"
                color: root.accentColor
                font.family: "MonaspiceKr Nerd Font"
                font.pixelSize: 24
            }

            Image {
                id: iconImage
                anchors.fill: parent
                anchors.margins: root.notificationImage ? 0 : 7
                source: root.notificationImage || (root.appIcon.startsWith("file://") || root.appIcon.startsWith("/")
                    ? root.appIcon : (root.appIcon ? Quickshell.iconPath(root.appIcon) : ""))
                fillMode: root.notificationImage ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                visible: status === Image.Ready
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: root.summary || root.appName || "Notification"
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: "MonaspiceKr Nerd Font"
                    font.pixelSize: 18
                    font.bold: true
                }

                Text {
                    visible: root.timestamp.length > 0
                    text: root.timestamp
                    color: Theme.overlay1
                    font.family: "MonaspiceKr Nerd Font"
                    font.pixelSize: 13
                }

                Text {
                    text: "󰅖"
                    visible: !!root.closeAction
                    color: closeMouse.containsMouse ? Theme.red : Theme.overlay1
                    font.family: "MonaspiceKr Nerd Font"
                    font.pixelSize: 18

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            mouse.accepted = true
                            if (root.closeAction) root.closeAction()
                        }
                    }
                }
            }

            Text {
                visible: root.appName.length > 0 && root.appName !== root.summary
                text: root.appName
                color: root.accentColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.family: "MonaspiceKr Nerd Font"
                font.pixelSize: 14
            }

            Text {
                visible: root.body.length > 0
                text: root.body
                textFormat: Text.PlainText
                color: root.accentOverride.length > 0 ? root.accentColor : Theme.subtext0
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.family: "MonaspiceKr Nerd Font"
                font.pixelSize: 16
            }

            Text {
                visible: root.actionLabel.length > 0
                text: root.actionLabel
                color: Theme.text
                font.family: "MonaspiceKr Nerd Font"
                font.pixelSize: 13
            }
        }
    }
}
