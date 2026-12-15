pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import ".."

BarPopup {
    id: root

    implicitWidth: 320
    implicitHeight: column.implicitHeight + 30
    property string picker: ""
    property bool expanded: true
    readonly property var nodes: visible ? Pipewire.nodes.values.filter(n => n.audio && (!n.isStream || n.isSink)) : []
    readonly property var apps: {
        const groups = new Map();
        for (const n of nodes) {
            if (!n.isStream || !n.ready) continue;
            const name = n.properties["application.name"] || n.description || n.name;
            if (!groups.has(name)) groups.set(name, {name, streams: []});
            groups.get(name).streams.push(n);
        }
        return Array.from(groups.values());
    }

    PwObjectTracker { objects: root.nodes }
    onVisibleChanged: if (!visible) picker = ""

    component Label: Text {
        color: Theme.text
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 13
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }

    component Divider: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.surface0
    }

    component Level: RowLayout {
        id: level
        required property var streams
        required property string icon
        property string label: ""
        property color accent: Theme.peach
        readonly property bool muted: streams.every(n => n.audio.muted)
        readonly property real volume: Math.max(0, ...streams.map(n => n.audio.volume))

        enabled: streams.length > 0
        opacity: enabled ? 1 : 0.5
        spacing: 9
        Layout.fillWidth: true

        Label {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 30
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 18
            color: level.muted ? Theme.red : level.accent
            text: level.muted ? "󰝟" : level.icon

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const mute = !level.muted;
                    for (const n of level.streams) n.audio.muted = mute;
                }
            }
        }

        Label {
            visible: level.label !== ""
            Layout.preferredWidth: 82
            text: level.label
        }

        MouseArea {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            cursorShape: Qt.PointingHandCursor

            function adjust(x: real) {
                const value = Math.max(0, Math.min(1, x / width));
                for (const n of level.streams) n.audio.volume = value;
            }
            onPressed: mouse => adjust(mouse.x)
            onPositionChanged: mouse => { if (pressed) adjust(mouse.x); }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Theme.surface0

                Rectangle {
                    width: parent.width * Math.min(1, level.volume)
                    height: parent.height
                    radius: 3
                    color: level.muted ? Theme.overlay0 : level.accent
                }
            }
        }

        Label {
            Layout.preferredWidth: 38
            horizontalAlignment: Text.AlignRight
            text: Math.round(level.volume * 100) + "%"
            color: level.muted ? Theme.overlay1 : Theme.text
        }
    }

    component Device: ColumnLayout {
        id: device
        required property bool output
        readonly property string title: output ? "Выход" : "Микрофон"
        readonly property PwNode current: output ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
        readonly property bool open: root.picker === title
        Layout.fillWidth: true
        spacing: 4

        MouseArea {
            id: header
            Layout.fillWidth: true
            implicitHeight: 26
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.picker = device.open ? "" : device.title

            RowLayout {
                anchors.fill: parent
                Label {
                    text: device.title
                    font.bold: true
                    font.pixelSize: 15
                }
                Label {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    horizontalAlignment: Text.AlignRight
                    text: device.current?.description.replace(/ (Analog Stereo|Mono)$/, "") || device.current?.name || "Нет устройств"
                    color: header.containsMouse ? Theme.peach : Theme.subtext1
                }
                Label { text: device.open ? "" : "" }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(count, 5) * 32
            visible: device.open
            clip: true
            model: device.open ? root.nodes.filter(n => !n.isStream && n.isSink === device.output) : []
            delegate: Rectangle {
                id: choice
                required property var modelData
                width: ListView.view.width
                height: 32
                radius: 5
                color: hover.containsMouse ? Theme.surface0 : Theme.mantle
                Label {
                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideMiddle
                    text: choice.modelData.description || choice.modelData.name
                    color: choice.modelData === device.current ? Theme.peach : Theme.text
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (device.output) Pipewire.preferredDefaultAudioSink = choice.modelData;
                        else Pipewire.preferredDefaultAudioSource = choice.modelData;
                        root.picker = "";
                    }
                }
            }
        }

        Level {
            streams: device.current ? [device.current] : []
            icon: device.output ? "󰋋" : "󰍬"
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.color: Theme.surface0
        radius: 8

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: 15
            spacing: 10

            Device { output: true }
            Divider {}
            Device { output: false }
            Divider {}

            MouseArea {
                id: toggle
                Layout.fillWidth: true
                implicitHeight: 26
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded

                RowLayout {
                    anchors.fill: parent
                    spacing: 9
                    Label { text: "󰒓"; font.pixelSize: 17 }
                    Label {
                        Layout.fillWidth: true
                        text: "Приложения"
                        font.bold: true
                        color: toggle.containsMouse ? Theme.peach : Theme.text
                    }
                    Label { text: root.apps.length; color: Theme.subtext0 }
                    Label { text: root.expanded ? "" : "" }
                }
            }

            Label {
                visible: root.expanded && !root.apps.length
                text: "Нет активных приложений"
                color: Theme.subtext0
            }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(count, 6) * 32
                visible: root.expanded && count > 0
                clip: true
                model: root.apps
                delegate: Level {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 32
                    streams: modelData.streams
                    label: modelData.name
                    icon: "󰎈"
                    accent: [Theme.green, Theme.lavender, Theme.blue][index % 3]
                }
            }
        }
    }
}
