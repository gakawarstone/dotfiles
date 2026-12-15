import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import ".."

BarPopup {
    id: popup

    property bool available: false
    property string detail: "No Codex usage snapshot"
    required property color primaryAccent
    property int primaryTarget: -1
    property int primaryLeft: 0
    property int secondaryTarget: -1
    property int secondaryLeft: 0
    property string primaryReset: "?"
    property string secondaryReset: "?"
    property bool reserveAvailable: false
    property bool reserveAllowed: false
    property int reserveUsed: 0
    property int reserveLeft: 0
    property string reserveReset: "?"
    property bool reserveLimitReached: false
    readonly property string popupFont: "MonaspiceKr Nerd Font"

    implicitWidth: content.width
    implicitHeight: content.height

    component PaceCard: Rectangle {
        id: card
        required property string label
        required property int remaining
        required property int target
        required property string resetTime
        required property color accent
        readonly property int delta: target - remaining

        Layout.fillWidth: true
        implicitHeight: rows.implicitHeight + 20
        color: "#29283e"
        radius: 11

        ColumnLayout {
            id: rows
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                spacing: 8
                Text {
                    text: card.remaining + "%"
                    color: card.accent
                    font.family: popup.popupFont
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    Layout.fillWidth: true
                    text: card.label
                    color: Theme.text
                    font.family: popup.popupFont
                    font.pixelSize: 12
                }
                Text {
                    text: card.resetTime
                    color: Theme.subtext1
                    font.family: popup.popupFont
                    font.pixelSize: 11
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 13
                radius: 4
                color: "#39374e"

                Item {
                    anchors.fill: parent
                    clip: true
                    Repeater {
                        model: Math.ceil(parent.width / 7) + 2
                        Rectangle {
                            required property int index
                            x: index * 7 - 5
                            y: -4
                            width: 1
                            height: 21
                            rotation: 40
                            color: "#49465d"
                        }
                    }
                }

                Rectangle {
                    width: parent.width * card.remaining / 100
                    height: parent.height
                    radius: 4
                    color: card.accent
                }

                Rectangle {
                    visible: card.target >= 0
                    x: Math.round((parent.width - width) * card.target / 100)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: parent.height + 8
                    color: Theme.base
                    radius: 3
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        color: "#eeeaff"
                        radius: 1
                    }
                }
            }

            RowLayout {
                visible: card.target >= 0
                Text {
                    Layout.fillWidth: true
                    text: "Target " + card.target + "%"
                    color: Theme.subtext1
                    font.family: popup.popupFont
                    font.pixelSize: 11
                }
                Text {
                    text: card.delta > 3 ? "↗ Ahead of pace" : card.delta < -3 ? "↘ Under pace" : "→ On pace"
                    color: card.delta > 3 ? "#ffbb96" : card.delta < -3 ? "#92dfcc" : "#d5c6ff"
                    font.family: popup.popupFont
                    font.pixelSize: 12
                }
            }
        }
    }

    component LimitRow: RowLayout {
        required property string label
        required property int remaining
        required property string resetTime
        required property color accent
        property bool enabledLimit: true

        Layout.fillWidth: true
        spacing: 9

        Text {
            text: parent.label
            color: parent.enabledLimit ? Theme.text : Theme.overlay2
            font.family: popup.popupFont
            font.pixelSize: 13
        }

        UsageBar {
            Layout.fillWidth: true
            value: parent.remaining
            fillColor: parent.accent
        }

        Text {
            text: parent.remaining + "%"
            color: parent.accent
            font.family: popup.popupFont
            font.pixelSize: 13
            font.bold: true
        }

        Text {
            text: parent.resetTime
            color: Theme.subtext0
            font.family: popup.popupFont
            font.pixelSize: 11
        }
    }

    Rectangle {
        id: content
        implicitWidth: 350
        implicitHeight: mainColumn.implicitHeight + 36
        color: Theme.base
        border.color: Theme.surface1
        radius: 17

        ColumnLayout {
            id: mainColumn
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰚩"
                    color: popup.primaryAccent
                    font.family: popup.popupFont
                    font.pixelSize: 21
                }

                Text {
                    Layout.fillWidth: true
                    text: "Codex"
                    color: Theme.text
                    font.family: popup.popupFont
                    font.pixelSize: 16
                    font.bold: true
                }

                Text {
                    visible: popup.available
                    text: "Remaining"
                    color: Theme.subtext0
                    font.family: popup.popupFont
                    font.pixelSize: 12
                }
            }

            ColumnLayout {
                visible: popup.available
                Layout.fillWidth: true
                spacing: 12

                PaceCard {
                    label: "Session"
                    remaining: popup.primaryLeft
                    target: popup.primaryTarget
                    resetTime: popup.primaryReset
                    accent: popup.primaryAccent
                }

                PaceCard {
                    label: "Weekly"
                    remaining: popup.secondaryLeft
                    target: popup.secondaryTarget
                    resetTime: popup.secondaryReset
                    accent: "#a6c8ff"
                }

                LimitRow {
                    visible: popup.reserveAvailable
                    label: "☾ Luna"
                    enabledLimit: popup.reserveAllowed && !popup.reserveLimitReached
                    remaining: popup.reserveLeft
                    resetTime: popup.reserveReset
                    accent: Theme.yellow
                }
            }

            Text {
                visible: !popup.available
                Layout.fillWidth: true
                text: popup.detail
                color: Theme.overlay2
                font.pixelSize: 14
                font.family: popup.popupFont
                wrapMode: Text.Wrap
            }
        }
    }
}
