import QtQuick
import QtQuick.Controls.Basic as Controls
import ".."

Controls.ToolButton {
    id: button
    implicitWidth: 30
    implicitHeight: 28
    font.pixelSize: 17
    palette.buttonText: Theme.text
    background: Rectangle {
        radius: 5
        color: button.down ? Theme.surface2 : button.hovered ? Theme.surface1 : "transparent"
    }
    palette.highlight: Theme.blue
    opacity: enabled ? 1 : 0.4
}
