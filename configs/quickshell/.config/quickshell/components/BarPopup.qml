import Quickshell
import QtQuick

PopupWindow {
    id: popup

    required property Item anchorItem

    property bool automatic: false
    visible: false
    grabFocus: !automatic

    property bool enteredMenu: false

    onVisibleChanged: {
        enteredMenu = false
        if (visible)
            BarPopupManager.opened(popup)
        else if (BarPopupManager.active === popup)
            BarPopupManager.active = null
    }

    HoverHandler {
        id: menuHover
        parent: popup.contentItem
        blocking: false
        onHoveredChanged: if (hovered && popup.visible) popup.enteredMenu = true
    }

    // A focus grab can clear the button's hover before the pointer moves.
    // Only count exits after the pointer has actually entered the menu.
    Timer {
        interval: 1000
        running: popup.visible && !popup.automatic && popup.enteredMenu && !menuHover.hovered
            && !(popup.anchorItem?.containsMouse ?? false)
        onTriggered: popup.visible = false
    }

    color: "transparent"
    anchor.item: anchorItem?.QsWindow.contentItem ?? null

    // Sample the button once. Resizing a neighbour or the popup's content
    // must not move an open menu under the pointer.
    anchor.onAnchoring: {
        const bar = popup.anchor.item
        if (popup.visible || !bar || !popup.anchorItem) return

        const button = popup.anchorItem
        const margin = 20
        const right = Math.max(0, bar.width - popup.implicitWidth - margin)
        // The entire bar is the fallback anchor for keyboard shortcuts.
        const center = button.width === bar.width ? bar.width
            : button.mapToItem(bar, button.width / 2, 0).x
        const x = Math.round(center - popup.implicitWidth / 2)
        popup.anchor.rect.x = Math.min(right, Math.max(margin, x))
        popup.anchor.rect.y = bar.height + 5
    }
}
