import QtQuick
import Quickshell.Services.Pipewire
import ".."

AudioControl {
    id: root

    implicitWidth: 18
    barIcon: ""
    node: Pipewire.defaultAudioSource
    label: "Microphone"
    icon: muted ? "󰍭" : "󰍬"
    accentColor: Theme.peach

    Rectangle {
        anchors.centerIn: parent
        width: 28
        height: 28
        radius: 6
        color: root.popup.visible && root.popup.anchorItem === root ? Theme.surface0 : "transparent"

        Repeater {
            model: [5, 10, 4]
            delegate: Rectangle {
                required property int index
                required property int modelData
                x: 7 + index * 6
                y: 6
                width: 2
                height: 16
                radius: 1
                color: root.muted ? root.mutedIconColor : root.accentColor

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.modelData
                    width: 6
                    height: 3
                    radius: 1.5
                    color: parent.color
                }
            }
        }

        Rectangle {
            visible: root.muted
            anchors.centerIn: parent
            width: 4
            height: 25
            rotation: -45
            radius: 2
            border.color: parent.color.a > 0 ? parent.color : Theme.base
            color: root.mutedIconColor
        }
    }
}
