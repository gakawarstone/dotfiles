import Quickshell
import Quickshell.Widgets
import QtQuick
import ".."

Item {
    id: root

    required property var item
    property int size: 32
    readonly property bool app: item?.kind === "app"
    // Empty when the icon theme lacks the icon. The grid glyph is shown then.
    readonly property string iconSource: app ? Quickshell.iconPath(item.icon, true) : ""
    readonly property bool pdfFile: item?.kind === "file" && /\.pdf$/i.test(item.path)

    implicitWidth: iconSource ? size : pdfFile ? pdfFrame.width : glyph.implicitWidth
    implicitHeight: size

    ClippingRectangle {
        anchors.fill: parent
        visible: root.iconSource.length > 0
        radius: root.size / 4
        color: "transparent"
        border.width: 0

        IconImage {
            anchors.fill: parent
            source: root.iconSource
            asynchronous: true
        }
    }

    Rectangle {
        id: pdfFrame
        anchors.centerIn: parent
        width: root.size * 0.75
        height: root.size * 0.9
        visible: root.pdfFile
        color: "transparent"
        border.color: Theme.mauve
        radius: root.size / 12

        Text {
            anchors.centerIn: parent
            text: "PDF"
            color: Theme.mauve
            font.family: "MonaspiceKr Nerd Font"
            font.pixelSize: root.size * 0.32
            font.bold: true
        }
    }

    Text {
        id: glyph
        anchors.centerIn: parent
        visible: !root.iconSource && !root.pdfFile
        text: root.app ? "󰀻" : root.item?.icon ?? ""
        color: Theme.mauve
        font.family: "MonaspiceKr Nerd Font"
        font.pixelSize: root.size * 0.7
    }
}
