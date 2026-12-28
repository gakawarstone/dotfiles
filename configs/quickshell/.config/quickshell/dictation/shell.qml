import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

// Settings of packages/dictate, which reads the file on every recording and works without it.
FloatingWindow {
    id: window

    title: "Dictation"
    visible: true
    color: Theme.base
    implicitWidth: 520
    implicitHeight: content.implicitHeight + 2 * content.anchors.margins
    minimumSize: Qt.size(420, implicitHeight)

    readonly property var models: [
        {
            id: "parakeet",
            name: "Parakeet",
            size: "707 МиБ",
            description: "Русский, немецкий, английский и другие языки."
        },
        {
            id: "tinyasr",
            name: "TinyASR",
            size: "43 МиБ",
            description: "Только русский и английский. Немецкий не знает."
        }
    ]
    property var settings: ({})
    // dictate falls back to Parakeet in the same way.
    readonly property string model: settings.model === "tinyasr" ? "tinyasr" : "parakeet"
    property string failure: ""

    readonly property string iconFont: "MonaspiceKr Nerd Font"
    readonly property color selectionFill: Qt.tint(Theme.base, Qt.alpha(Theme.mauve, 0.13))
    readonly property color selectionBorder: Qt.tint(Theme.surface1, Qt.alpha(Theme.mauve, 0.44))

    function parse(text: string): var {
        try {
            const value = JSON.parse(text)
            return value && typeof value === "object" && !Array.isArray(value) ? value : {}
        } catch (error) {
            return {}
        }
    }

    function choose(id: string) {
        failure = ""
        // Keeps changes from elsewhere, and FileView skips writing the text that it read last.
        file.reload()
        file.waitForJob()
        file.setText(JSON.stringify(Object.assign({}, settings, { model: id }), null, 2) + "\n")
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/dictate/settings.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: window.settings = window.parse(text())
        onLoadFailed: window.settings = {}
        onSaved: {
            window.settings = window.parse(text())
            // Starts to watch a file that did not exist before.
            reload()
        }
        onSaveFailed: error => window.failure = "Не удалось сохранить настройку: " + FileViewError.toString(error)
    }

    Connections {
        target: Quickshell
        function onLastWindowClosed() { Qt.quit() }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: Qt.quit()
    }

    component Caption: Text {
        color: Theme.subtext0
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    component Heading: Caption {
        color: Theme.text
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            spacing: 10

            Text {
                text: "󰍬"
                font.family: window.iconFont
                font.pixelSize: 23
                color: Theme.mauve
                Accessible.ignored: true
            }

            Heading {
                Layout.fillWidth: true
                text: window.title
                font.pixelSize: 22
            }
        }

        Caption {
            text: "Модель распознавания"
            font.weight: Font.DemiBold
        }

        Repeater {
            id: cards
            model: window.models

            delegate: AbstractButton {
                id: card
                required property var modelData
                required property int index
                readonly property bool selected: modelData.id === window.model

                Layout.fillWidth: true
                padding: 12
                hoverEnabled: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.name
                Accessible.description: modelData.description
                Accessible.checkable: true
                Accessible.checked: selected
                Component.onCompleted: if (selected) forceActiveFocus()
                onClicked: window.choose(modelData.id)
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
                Keys.onUpPressed: cards.itemAt(index - 1)?.forceActiveFocus(Qt.TabFocusReason)
                Keys.onDownPressed: cards.itemAt(index + 1)?.forceActiveFocus(Qt.TabFocusReason)

                background: Rectangle {
                    radius: 8
                    color: card.selected ? window.selectionFill : card.hovered ? Theme.surface0 : Theme.mantle
                    border.color: card.visualFocus ? Theme.mauve
                        : card.selected ? window.selectionBorder : Theme.surface1
                }

                contentItem: RowLayout {
                    spacing: 12

                    Rectangle {
                        implicitWidth: 16
                        implicitHeight: 16
                        radius: 8
                        color: "transparent"
                        border.width: 2
                        border.color: card.selected ? Theme.mauve : Theme.overlay1

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.mauve
                            visible: card.selected
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            Heading {
                                Layout.fillWidth: true
                                text: card.modelData.name
                            }

                            Caption { text: card.modelData.size }
                        }

                        Caption {
                            Layout.fillWidth: true
                            text: card.modelData.description
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }

        Caption {
            Layout.fillWidth: true
            text: window.failure || "Выбор действует со следующей записи."
            color: window.failure ? Theme.peach : Theme.subtext0
            wrapMode: Text.Wrap
        }
    }
}
