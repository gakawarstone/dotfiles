import QtQuick
import QtQuick.Layouts
import ".."

BarPopup {
    id: popup

    required property var codex
    required property var claude
    required property color codexAccent
    required property color codexWeeklyAccent
    required property color claudeAccent
    required property color claudeWeeklyAccent
    readonly property string popupFont: "MonaspiceKr Nerd Font"

    implicitWidth: content.width
    implicitHeight: content.height

    component Label: Text {
        color: Theme.text
        font.family: popup.popupFont
        font.pixelSize: 12
    }

    component LimitRow: RowLayout {
        id: row
        required property string label
        required property int remaining
        required property string resetTime
        required property color accent
        property int target: -1
        property bool enabledLimit: true

        Layout.fillWidth: true
        spacing: 8

        Label {
            Layout.preferredWidth: 56
            text: row.label
            color: row.enabledLimit ? Theme.text : Theme.overlay2
        }

        Rectangle {
            id: track
            Layout.fillWidth: true
            implicitHeight: 9
            radius: 4
            color: Theme.surface0

            Item {
                anchors.fill: parent
                clip: true
                Repeater {
                    model: Math.ceil(track.width / 7) + 2
                    Rectangle {
                        required property int index
                        x: index * 7 - 5
                        y: -4
                        width: 1
                        height: 17
                        rotation: 40
                        color: Theme.surface1
                    }
                }
            }

            Rectangle {
                width: parent.width * row.remaining / 100
                height: parent.height
                radius: 4
                color: row.accent
            }

            // Where the remaining limit would be at an even pace.
            Rectangle {
                visible: row.target >= 0
                x: Math.round((parent.width - width) * row.target / 100)
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: parent.height + 6
                color: Theme.base
                radius: 3
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: Theme.text
                    radius: 1
                }
            }
        }

        Label {
            Layout.preferredWidth: 38
            horizontalAlignment: Text.AlignRight
            text: row.remaining + "%"
            color: row.accent
            font.pixelSize: 13
            font.bold: true
        }

        Label {
            Layout.preferredWidth: Math.max(52, implicitWidth)
            horizontalAlignment: Text.AlignRight
            text: row.resetTime
            color: Theme.subtext0
            font.pixelSize: 11
        }
    }

    component Limits: ColumnLayout {
        id: limits
        required property var snapshot
        required property color accent
        required property color weeklyAccent

        Layout.fillWidth: true
        spacing: 9

        LimitRow {
            visible: !!limits.snapshot.ok
            label: "Session"
            remaining: limits.snapshot.primary ?? 0
            target: limits.snapshot.primary_target ?? -1
            resetTime: limits.snapshot.primary_reset || "?"
            accent: limits.accent
        }

        LimitRow {
            visible: !!limits.snapshot.ok
            label: "Weekly"
            remaining: limits.snapshot.secondary ?? 0
            target: limits.snapshot.secondary_target ?? -1
            resetTime: limits.snapshot.secondary_reset || "?"
            accent: limits.weeklyAccent
        }

        Label {
            visible: !limits.snapshot.ok
            Layout.fillWidth: true
            text: limits.snapshot.detail || "Loading…"
            color: Theme.overlay2
            wrapMode: Text.Wrap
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
            spacing: 11

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    text: "󰚩"
                    color: popup.codexAccent
                    font.pixelSize: 21
                }

                Label {
                    Layout.fillWidth: true
                    text: "Codex"
                    font.pixelSize: 16
                    font.bold: true
                }

                Label {
                    text: "Remaining"
                    color: Theme.subtext0
                }
            }

            Limits {
                snapshot: popup.codex
                accent: popup.codexAccent
                weeklyAccent: popup.codexWeeklyAccent
            }

            LimitRow {
                visible: !!popup.codex.reserve_available
                label: "☾ Luna"
                enabledLimit: !!popup.codex.reserve_allowed && !popup.codex.reserve_limit_reached
                remaining: popup.codex.reserve ?? 0
                resetTime: popup.codex.reserve_reset || "?"
                accent: Theme.yellow
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 3
                Layout.bottomMargin: 3
                implicitHeight: 1
                color: Theme.surface0
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ClaudeMark {
                    size: 20
                    color: popup.claudeAccent
                }

                Label {
                    Layout.fillWidth: true
                    text: "Claude"
                    font.pixelSize: 16
                    font.bold: true
                }
            }

            Limits {
                snapshot: popup.claude
                accent: popup.claudeAccent
                weeklyAccent: popup.claudeWeeklyAccent
            }
        }
    }
}
