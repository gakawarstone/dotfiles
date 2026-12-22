pragma Singleton

import QtQuick

QtObject {
    property var active: null

    function opened(menu) {
        if (active && active !== menu)
            active.visible = false
        active = menu
    }
}
