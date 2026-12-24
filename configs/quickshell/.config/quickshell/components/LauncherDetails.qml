import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import ".." as Launcher

// The right side of the launcher: what the selected item is and what it can do.
Rectangle {
    id: root

    property var item: null
    property string description: ""
    property var windows: []
    property var actions: []
    signal windowActivated(var window)

    readonly property string filePath: item?.kind === "file" ? item.path : ""
    readonly property bool imageFile: /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(filePath)
    property string fileInfo: ""
    property string fileText: ""

    color: Launcher.Theme.mantle

    function readFile() {
        if (!filePath)
            return
        // onExited starts the next read after the old process has stopped.
        if (fileProcess.running) {
            fileProcess.running = false
            return
        }
        fileProcess.path = filePath
        fileProcess.command = ["sh", "-c", 'stat -L -c "%s %Y" -- "$1" && { [ -n "$2" ] || head -c 4096 -- "$1"; }',
                               "sh", filePath, imageFile ? "image" : ""]
        fileProcess.running = true
    }

    function formatSize(bytes) {
        if (bytes < 1024)
            return bytes + " B"
        const units = ["KB", "MB", "GB", "TB"]
        let unit = -1
        do {
            bytes /= 1024
            unit++
        } while (bytes >= 1024 && unit < units.length - 1)
        return bytes.toFixed(bytes < 10 ? 1 : 0) + " " + units[unit]
    }

    onFilePathChanged: {
        fileInfo = ""
        fileText = ""
        fileTimer.restart()
    }

    Timer {
        id: fileTimer
        interval: 60
        onTriggered: root.readFile()
    }

    Process {
        id: fileProcess
        property string path
        stdout: StdioCollector { id: fileOutput }
        onExited: exitCode => {
            if (path !== root.filePath) {
                root.readFile()
                return
            }
            if (exitCode !== 0)
                return
            const output = fileOutput.text
            const lineEnd = output.indexOf("\n")
            const stat = output.slice(0, lineEnd).split(" ").map(Number)
            const content = output.slice(lineEnd + 1)
            root.fileInfo = root.formatSize(stat[0]) + " · " + Qt.formatDateTime(new Date(stat[1] * 1000), "d MMM yyyy, HH:mm")
            // The 4096-byte cut can split the last character. Other invalid characters mean binary data.
            root.fileText = /[\0\ufffd]/.test(content.replace(/\ufffd+$/, "")) ? "" : content.replace(/\t/g, "    ")
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 26
        anchors.bottomMargin: 16
        visible: root.item !== null
        spacing: 0

        LauncherIcon {
            item: root.item
            size: 80
            Layout.bottomMargin: 18
        }

        Text {
            Layout.fillWidth: true
            text: root.item?.label ?? ""
            textFormat: Text.PlainText
            color: Launcher.Theme.text
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.pixelSize: 25
            font.weight: Font.DemiBold
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: 5
            text: root.description
            textFormat: Text.PlainText
            color: Launcher.Theme.subtext0
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.pixelSize: 17
        }

        Text {
            Layout.fillWidth: true
            Layout.topMargin: 3
            visible: text.length > 0
            text: root.fileInfo
            color: Launcher.Theme.subtext0
            elide: Text.ElideRight
            font.pixelSize: 17
        }

        // The first window is the one that "Go to window" and "Close window" use.
        Repeater {
            model: root.windows.slice(0, 5)

            Rectangle {
                id: windowRow
                required property var modelData
                required property int index

                Layout.fillWidth: true
                Layout.topMargin: index === 0 ? 16 : 2
                Layout.leftMargin: -10
                Layout.rightMargin: -10
                implicitHeight: 36
                radius: 9
                color: windowMouse.containsMouse ? Launcher.Theme.surface0 : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: windowRow.modelData.title
                        textFormat: Text.PlainText
                        color: windowRow.index === 0 ? Launcher.Theme.text : Launcher.Theme.subtext0
                        elide: Text.ElideRight
                        font.pixelSize: 16
                    }

                    Text {
                        text: windowRow.modelData.workspace ? "ws " + windowRow.modelData.workspace : ""
                        color: Launcher.Theme.subtext0
                        font.pixelSize: 15
                    }
                }

                MouseArea {
                    id: windowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.windowActivated(windowRow.modelData)
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 16
            Layout.bottomMargin: 12
            clip: true

            Image {
                anchors.fill: parent
                visible: root.imageFile
                source: root.imageFile ? "file://" + root.filePath.split("/").map(encodeURIComponent).join("/") : ""
                sourceSize.width: 900
                sourceSize.height: 900
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                verticalAlignment: Image.AlignTop
                asynchronous: true
            }

            Text {
                anchors.fill: parent
                visible: !root.imageFile
                text: root.fileText
                textFormat: Text.PlainText
                color: Launcher.Theme.subtext1
                font.family: "MonaspiceKr Nerd Font"
                font.pixelSize: 14
                lineHeight: 1.25
            }
        }

        Repeater {
            model: root.actions

            Item {
                id: actionRow
                required property var modelData
                required property int index

                Layout.fillWidth: true
                implicitHeight: 40

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: actionRow.modelData.label
                    color: actionRow.index === 0 || actionMouse.containsMouse ? Launcher.Theme.text : Launcher.Theme.subtext1
                    font.pixelSize: 17
                    font.weight: actionRow.index === 0 ? Font.DemiBold : Font.Normal
                }

                Launcher.LauncherKeycap {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: actionRow.modelData.shortcut
                }

                MouseArea {
                    id: actionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: actionRow.modelData.run()
                }
            }
        }
    }
}
