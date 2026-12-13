import Quickshell
import QtQuick

PopupWindow {
    id: popup

    required property Item anchorItem

    color: "transparent"
    anchor.item: anchorItem?.QsWindow.contentItem ?? null
    anchor.rect.y: (anchor.item?.height ?? 0) + 5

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
    }
}
