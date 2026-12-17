//@ pragma AppId gkmail

import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        id: win

        title: "GKMail"
        visible: true
        minimumSize: Qt.size(820, 480)
        implicitWidth: 1120
        implicitHeight: 680
        color: board.color

        Connections {
            function onLastWindowClosed() {
                Qt.quit();
            }

            target: Quickshell
        }

        Shortcut {
            sequences: [StandardKey.Quit]
            onActivated: Qt.quit()
        }

        Shortcut {
            sequences: [StandardKey.Close]
            onActivated: Qt.quit()
        }

        Rectangle {
            id: board

            property int selected: 0
            property var mail: []
            readonly property var current: mail[selected] || ({
            })
            property string status: "Загрузка почты…"
            property string message: ""
            property string attachments: ""
            property bool unavailable: false
            property bool partial: false
            readonly property string activeUid: current.uid || ""
            readonly property color ink: "#cdd6f4"
            readonly property color soft: "#a6adc8"
            readonly property color dim: "#9399b2"
            readonly property color tint: "#89b4fa"

            function refresh() {
                if (!indexer.running)
                    indexer.running = true;

            }

            function openLetter() {
                if (!current.uid)
                    return ;

                message = "Загрузка…";
                attachments = "";
                page.contentY = 0;
                delay.restart();
            }

            anchors.fill: parent
            focus: true
            onActiveUidChanged: openLetter()
            Component.onCompleted: refresh()
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_F5)
                    refresh();

                if (!mail.length)
                    return ;

                if (event.key === Qt.Key_Down)
                    selected = (selected + 1) % mail.length;

                if (event.key === Qt.Key_Up)
                    selected = (selected + mail.length - 1) % mail.length;

            }
            color: "#1e1e2e"

            Timer {
                interval: 60000
                repeat: true
                running: true
                onTriggered: board.refresh()
            }

            Process {
                id: indexer

                command: ["python3", Quickshell.shellPath("inbox.py")]

                stdout: StdioCollector {
                    onStreamFinished: {
                        const data = JSON.parse(text || '{"error":true}');
                        board.partial = !!data.errors || !!data.error;
                        if (!data.items || (board.partial && !data.items.length)) {
                            board.status = "Не удалось прочитать профиль Thunderbird";
                            return ;
                        }
                        const key = board.current.uid;
                        const next = data.items.findIndex((m) => {
                            return m.uid === key;
                        });
                        if (JSON.stringify(board.mail) !== JSON.stringify(data.items))
                            board.mail = data.items;

                        board.selected = Math.max(0, next);
                        board.status = "Нет входящих писем";
                        if (board.unavailable)
                            board.openLetter();

                    }
                }

            }

            Timer {
                id: delay

                interval: 80
                onTriggered: {
                    if (loader.running) {
                        restart();
                        return ;
                    }
                    if (!board.current.uid)
                        return ;

                    loader.uid = board.current.uid;
                    loader.running = true;
                }
            }

            Process {
                id: loader

                property string uid: ""

                command: ["python3", Quickshell.shellPath("inbox.py"), uid]

                stdout: StdioCollector {
                    onStreamFinished: {
                        if (loader.uid !== board.current.uid)
                            return ;

                        const data = JSON.parse(text || '{"error":true}');
                        board.unavailable = !!data.error;
                        board.message = data.text || "Письмо недоступно локально. Откройте его в Thunderbird.";
                        board.attachments = data.files || "";
                    }
                }

            }

            Rectangle {
                width: 372
                height: parent.height
                color: "#181825"

                Label {
                    x: 38
                    y: 40
                    text: "Входящие"
                    px: 25
                    font.weight: Font.DemiBold
                }

                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: 38
                    y: 48
                    text: (board.partial ? "⚠  " : "") + String(board.mail.length).padStart(2, "0")
                    px: 14
                    color: board.dim
                }

                ListView {
                    x: 18
                    y: 100
                    width: 336
                    height: parent.height - 122
                    model: board.mail
                    currentIndex: board.selected
                    highlightMoveDuration: 0
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    delegate: Item {
                        required property int index
                        required property var modelData
                        readonly property bool chosen: index === board.selected

                        width: 336
                        height: 79

                        Rectangle {
                            width: 336
                            height: 75
                            radius: 12
                            color: chosen ? "#283249" : hit.containsMouse ? "#15393954" : "transparent"

                            Rectangle {
                                visible: chosen
                                x: 9
                                y: 23
                                width: 6
                                height: 6
                                radius: 3
                                color: board.tint
                            }

                            Label {
                                x: 24
                                y: 14
                                text: modelData.sender
                                width: 208
                                elide: Text.ElideRight
                                font.weight: Font.Medium
                                color: chosen ? board.tint : board.ink
                            }

                            Label {
                                x: 24
                                y: 40
                                text: modelData.subject
                                width: 294
                                elide: Text.ElideRight
                                color: board.soft
                            }

                            Label {
                                anchors.right: parent.right
                                anchors.rightMargin: 19
                                y: 16
                                text: modelData.date
                                px: 13
                                color: board.dim
                            }

                            Hit {
                                id: hit

                                onClicked: board.selected = index
                            }

                        }

                    }

                }

            }

            Label {
                visible: !board.mail.length
                x: 444
                y: 89
                text: board.status
                color: board.soft
            }

            Flickable {
                id: page

                visible: board.mail.length > 0
                width: Math.min(760, parent.width - 452)
                height: parent.height - 84
                x: 372 + (parent.width - 372 - width) / 2
                y: 42
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: letter.height + 94
                contentWidth: width

                Column {
                    id: letter

                    y: 47
                    width: parent.width
                    spacing: 24

                    Row {
                        spacing: 15

                        Rectangle {
                            width: 42
                            height: 42
                            radius: 21
                            color: "#313d58"

                            Label {
                                anchors.centerIn: parent
                                text: board.current.initials || ""
                                font.weight: Font.Medium
                            }

                        }

                        Label {
                            y: 9
                            text: board.current.sender || ""
                            color: board.tint
                            px: 17
                            width: Math.min(implicitWidth, letter.width - 180)
                            elide: Text.ElideRight
                        }

                        Label {
                            y: 10
                            text: "·    " + (board.current.date || "")
                            color: board.dim
                        }

                    }

                    Label {
                        text: board.current.subject || ""
                        px: 34
                        font.weight: Font.DemiBold
                        width: parent.width
                        wrapMode: Text.Wrap
                    }

                    Item {
                        width: 1
                        height: 6
                    }

                    Copy {
                        width: parent.width
                    }

                }

            }

            component Label: Text {
                property int px: 16

                textFormat: Text.PlainText
                font.family: "Adwaita Sans"
                font.pixelSize: px
                color: board.ink
            }

            component Hit: MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
            }

            component Attachment: Row {
                spacing: 10

                Label {
                    text: "\u{f03e2}"
                    font.family: "Symbols Nerd Font"
                    px: 18
                    color: board.tint
                }

                Label {
                    text: board.attachments
                    width: letter.width - 36
                    wrapMode: Text.Wrap
                    px: 15
                    color: board.soft
                }

            }

            component Copy: Column {
                property int fontSize: 19

                spacing: 34

                Label {
                    width: parent.width
                    text: board.message
                    wrapMode: Text.Wrap
                    px: parent.fontSize
                    lineHeight: 1.36
                    lineHeightMode: Text.ProportionalHeight
                }

                Attachment {
                    visible: board.attachments.length > 0
                }

            }

        }

    }

}
