import QtQuick
import Quickshell
import Quickshell.Io

Image {
    required property color accent

    FileView {
        id: mark
        path: Quickshell.shellPath("components/playstation-mark.svg")
        blockLoading: true
    }

    source: "data:image/svg+xml," + encodeURIComponent(mark.text().replace("#fff", accent.toString()))
    sourceSize: Qt.size(width, height)
    fillMode: Image.PreserveAspectFit
}
