import QtQuick
import QtQuick.Layouts
import "."

MouseArea {
    implicitWidth: logo.width
    implicitHeight: logo.height
    Layout.fillHeight: true
    cursorShape: Qt.PointingHandCursor
    onClicked: Ps5Status.refresh()

    Accessible.role: Accessible.Button
    Accessible.name: "PS5 Pro · " + Ps5Status.statusText
    Accessible.onPressAction: Ps5Status.refresh()

    Ps5Mark {
        id: logo
        anchors.centerIn: parent
        width: 22
        height: 18
        accent: Ps5Status.statusColor
    }
}
