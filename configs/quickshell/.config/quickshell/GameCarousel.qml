pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Controls.Basic as Controls
import "."

Item {
    id: carousel

    required property var games
    required property int selectedIndex
    required property string statusText
    required property bool statusError
    required property string emptyText
    signal selected(int index)
    signal launchRequested()

    readonly property var game: games[selectedIndex] ?? null
    readonly property int beforeCount: Math.min(2, Math.floor(Math.max(0, games.length - 1) / 2))
    readonly property int afterCount: Math.min(2, Math.floor(games.length / 2))
    readonly property int captionGap: Math.max(16, Math.round(height * 0.02))
    readonly property int posterWidth: Math.floor(Math.min(width * 0.24,
        Math.max(0, height - caption.height - captionGap - 28) * 0.75))
    readonly property int posterHeight: Math.round(posterWidth * 4 / 3)
    readonly property rect posterRect: Qt.rect(Math.round((width - posterWidth) / 2),
        Math.max(0, Math.round((height - posterHeight - caption.height - captionGap) / 2)), posterWidth, posterHeight)

    clip: true

    Repeater {
        model: carousel.visible && carousel.game ? 1 + carousel.beforeCount + carousel.afterCount : 0

        delegate: Rectangle {
            id: card
            required property int index
            readonly property int offset: index - carousel.beforeCount
            readonly property int distance: Math.abs(offset)
            readonly property int gameIndex: (carousel.selectedIndex + offset + carousel.games.length) % carousel.games.length
            readonly property var game: carousel.games[gameIndex]
            readonly property real scaleFactor: distance === 0 ? 1 : distance === 1 ? 0.76 : 0.65

            width: Math.round(carousel.posterRect.width * scaleFactor)
            height: Math.round(carousel.posterRect.height * scaleFactor)
            x: Math.round(carousel.posterRect.x + (carousel.posterRect.width - width) / 2
                + Math.sign(offset) * (distance === 1 ? 0.94 : 1.71) * carousel.posterRect.width)
            y: Math.round(carousel.posterRect.y + (carousel.posterRect.height - height) / 2)
            color: Theme.surface0
            clip: true

            Image {
                id: cover
                anchors.fill: parent
                source: card.game?.cover || card.game?.artwork || ""
                fillMode: Image.PreserveAspectCrop
                mipmap: true
                asynchronous: true
                retainWhileLoading: true
            }

            Column {
                anchors.centerIn: parent
                width: parent.width * 0.8
                visible: cover.status === Image.Null || cover.status === Image.Error
                spacing: 12

                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width * 0.64, card.height * 0.4)
                    height: width
                    visible: status === Image.Ready
                    source: card.game?.icon ? Quickshell.iconPath(card.game.icon) : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Text {
                    width: parent.width
                    text: card.game?.name || ""
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    color: Theme.text
                    font.pixelSize: Math.max(14, Math.min(card.width * 0.11, 28))
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                anchors.fill: parent
                color: card.distance === 0 || choose.containsMouse ? "transparent" : Qt.alpha(Theme.crust, 0.20)
                border.color: card.distance === 0 ? Theme.mauve : Qt.alpha(Theme.text, 0.20)
                border.width: card.distance === 0 ? 3 : 1
            }

            MouseArea {
                id: choose
                anchors.fill: parent
                enabled: card.distance !== 0
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: carousel.selected(card.gameIndex)
            }
        }
    }

    Column {
        id: caption
        anchors.top: parent.top
        anchors.topMargin: carousel.posterRect.y + carousel.posterRect.height + carousel.captionGap
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * 0.9
        visible: !!carousel.game
        spacing: 8

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: carousel.game?.name || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.text
            font.pixelSize: Math.min(48, Math.max(26, carousel.width * 0.028))
            font.weight: Font.DemiBold
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: [carousel.game?.source, (carousel.selectedIndex + 1) + " / " + carousel.games.length]
                .filter(Boolean).join(" · ")
            color: Theme.subtext1
            font.pixelSize: 22
        }

        Item {
            id: actions
            anchors.horizontalCenter: parent.horizontalCenter
            width: playButton.width + 112
            height: playButton.height

            Controls.Button {
                id: playButton
                anchors.centerIn: parent
                text: "▶  Запустить"
                hoverEnabled: true
                horizontalPadding: 24
                verticalPadding: 12
                font.pixelSize: 22
                font.weight: Font.DemiBold
                onClicked: carousel.launchRequested()

                contentItem: Text {
                    text: playButton.text
                    font: playButton.font
                    color: Theme.crust
                }

                background: Rectangle {
                    radius: 10
                    color: playButton.hovered ? Theme.lavender : Theme.mauve
                }
            }

            Repeater {
                model: carousel.games.length > 1 ? [-1, 1] : []

                delegate: Controls.ToolButton {
                    id: step
                    required property int modelData
                    anchors.verticalCenter: actions.verticalCenter
                    x: modelData < 0 ? 0 : actions.width - width
                    width: 44
                    height: 44
                    text: modelData < 0 ? "‹" : "›"
                    Accessible.name: modelData < 0 ? "Предыдущая игра" : "Следующая игра"
                    hoverEnabled: true
                    onClicked: carousel.selected(carousel.selectedIndex + modelData)

                    contentItem: Text {
                        text: step.text
                        color: Theme.text
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 30
                    }

                    background: Rectangle {
                        radius: 10
                        color: step.hovered ? Theme.surface0 : "transparent"
                    }
                }
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            horizontalAlignment: Text.AlignHCenter
            text: carousel.statusText
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: carousel.statusError ? Theme.red : Theme.subtext1
            font.pixelSize: 22
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !carousel.game
        text: carousel.emptyText
        color: Theme.subtext1
        font.pixelSize: 24
    }
}
