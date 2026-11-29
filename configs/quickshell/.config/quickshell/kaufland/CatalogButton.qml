import QtQuick
import QtQuick.Controls.Basic
import "."

Button {
    id: button

    font.pixelSize: 13
    font.weight: Font.DemiBold
    topPadding: 7
    bottomPadding: 7
    leftPadding: 10
    rightPadding: 10

    contentItem: Text {
        text: button.text
        font: button.font
        color: !button.enabled ? Theme.subtext0 : button.checked ? Theme.mauve : Theme.text
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
    }

    background: Rectangle {
        radius: 6
        color: button.checked ? Qt.tint(Theme.base, Qt.alpha(Theme.mauve, 0.13))
            : button.down ? Theme.surface1 : button.hovered ? Theme.surface0 : Theme.mantle
        border.color: button.visualFocus ? Theme.mauve
            : button.checked ? Qt.tint(Theme.surface1, Qt.alpha(Theme.mauve, 0.44)) : Theme.surface1
    }
}
