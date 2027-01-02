import QtQuick
import QtQuick.Shapes
import Quickshell
import ".."

MouseArea {
    id: root

    required property string action
    required property string label
    // SVG path around the center of the button.
    required property string path
    required property color color

    implicitWidth: 56
    implicitHeight: 56
    onClicked: Quickshell.execDetached(["hyprctl", "eval", `require("hosts.ipad-dock").${action}()`])

    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked(null)

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: root.pressed ? Theme.surface2 : Theme.surface0
    }

    Shape {
        x: root.width / 2
        y: root.height / 2
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: 3
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.path }
        }
    }
}
