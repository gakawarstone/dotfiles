import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Wayland
import ".."

BarPopup {
    id: popup

    property bool available: false
    property string detail: "No Codex usage snapshot"
    property string statusColor: "muted"
    property int primaryUsed: 0
    property int primaryLeft: 0
    property int secondaryUsed: 0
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

    function barColor(value) {
        if (value > 50) return Theme.green
        if (value > 25) return Theme.yellow
        return Theme.red
    }

    implicitWidth: content.width
    implicitHeight: content.height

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
                    color: Theme.red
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

                Rectangle {
                    id: primaryCard
                    readonly property color accent: popup.barColor(popup.primaryLeft)
                    Layout.fillWidth: true
                    implicitHeight: primaryColumn.implicitHeight + 24
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.alpha(primaryCard.accent, 0.15) }
                        GradientStop { position: 1; color: Qt.alpha(primaryCard.accent, 0.08) }
                    }
                    radius: 13

                    ColumnLayout {
                        id: primaryColumn
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: "5 hours"
                                color: Theme.subtext0
                                font.family: popup.popupFont
                                font.pixelSize: 11
                            }

                            Text {
                                text: "Reset in"
                                color: Theme.subtext0
                                font.family: popup.popupFont
                                font.pixelSize: 11
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                text: popup.primaryLeft + "%"
                                color: primaryCard.accent
                                font.family: popup.popupFont
                                font.pixelSize: 32
                                font.bold: true
                            }

                            Text {
                                text: popup.primaryReset
                                color: Theme.rosewater
                                font.family: popup.popupFont
                                font.pixelSize: 32
                                font.bold: true
                            }
                        }

                        UsageBar {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            value: popup.primaryLeft
                            fillColor: primaryCard.accent
                        }
                    }
                }

                LimitRow {
                    label: "Week"
                    remaining: popup.secondaryLeft
                    resetTime: popup.secondaryReset
                    accent: popup.barColor(popup.secondaryLeft)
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
