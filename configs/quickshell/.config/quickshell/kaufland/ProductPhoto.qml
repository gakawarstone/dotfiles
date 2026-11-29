import QtQuick
import "."

Rectangle {
    id: frame

    property alias source: photo.source
    property string productName: ""
    property bool hasPhoto: false
    property int inset: 8
    property int decodeSize: 400

    radius: 10
    color: photo.status === Image.Ready ? "white" : Theme.mantle

    Image {
        id: photo
        anchors.fill: parent
        anchors.margins: frame.inset
        sourceSize: Qt.size(frame.decodeSize, frame.decodeSize)
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
        Accessible.name: frame.productName
    }

    Text {
        anchors.centerIn: parent
        visible: photo.status !== Image.Ready
        text: frame.hasPhoto && photo.status !== Image.Error ? "Загружаю фото…" : "Фото недоступно"
        color: Theme.subtext0
        font.pixelSize: 12
    }
}
