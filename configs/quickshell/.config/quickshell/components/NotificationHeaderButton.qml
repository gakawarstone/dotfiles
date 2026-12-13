import QtQuick
import QtQuick.Controls.Basic as Controls
import ".."

Controls.Button {
    id: button
    required property string glyph
    implicitWidth: 31
    implicitHeight: 31
    padding: 0

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    contentItem: Text {
        text: button.glyph
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: 18
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: button.hovered ? Theme.red : Theme.subtext1
    }

    background: Rectangle {
        radius: 8
        color: button.hovered ? Qt.alpha(Theme.red, 0.14)
            : button.flat ? "transparent" : Qt.alpha(Theme.text, 0.06)
    }
}
