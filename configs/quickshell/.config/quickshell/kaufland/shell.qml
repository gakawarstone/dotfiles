import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."
import "OfferFormat.js" as OfferFormat

FloatingWindow {
    id: window

    title: "Акции Kaufland"
    implicitWidth: 980
    implicitHeight: 830
    minimumSize: Qt.size(570, 420)
    visible: true
    color: Theme.base

    readonly property string iconFont: "MonaspiceKr Nerd Font"
    readonly property color selectionFill: Qt.tint(Theme.base, Qt.alpha(Theme.mauve, 0.13))
    readonly property color selectionBorder: Qt.tint(Theme.surface1, Qt.alpha(Theme.mauve, 0.44))
    property bool thumbnailWorkerReady: false
    property bool thumbnailWorkerFailed: false
    property var thumbnailSources: ({})
    readonly property var pendingThumbnails: new Map()
    readonly property string storeId: (Quickshell.env("KAUFLAND_STORE") || "DE5083").trim().toUpperCase().replace(/^(?!DE)/, "DE")
    property var catalog: null
    property var selectedOffer: null
    property bool returnToSearch: false
    property string status: ""
    readonly property var offers: catalog ? catalog.offers : []
    readonly property var categories: {
        const names = new Set()
        for (const offer of offers)
            for (const category of offer.categories)
                names.add(category)
        return ["Все категории"].concat(Array.from(names).sort((a, b) => a.localeCompare(b)))
    }
    readonly property var shownOffers: {
        const keywords = normalize(search.text).trim().split(/\s+/)
        const category = categoryFilter.currentIndex > 0 ? categoryFilter.currentText : ""
        return offers.filter(offer => {
            if ((cardFilter.checked && !offer.cardPrice) || (category && !offer.categories.includes(category)))
                return false
            const terms = normalize([offer.name, offer.unit, ...offer.categories].join(" "))
            return keywords.every(keyword => terms.includes(keyword))
        })
    }

    function normalize(text: string): string {
        return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/ß/g, "ss")
    }

    function setData(payload: string): bool {
        try {
            const parsed = JSON.parse(payload)
            if (parsed.store !== storeId || !Array.isArray(parsed.offers))
                return false
            catalog = parsed
            categoryFilter.currentIndex = 0
            return true
        } catch (error) {
            console.warn("Kaufland:", error)
            return false
        }
    }

    function openOffer(offer) {
        if (!offer)
            return
        returnToSearch = search.activeFocus
        selectedOffer = offer
    }

    function closeOffer() {
        selectedOffer = null
        if (returnToSearch)
            search.forceActiveFocus()
        else
            grid.forceActiveFocus()
    }

    function offerUrl(offer) {
        if (!catalog || !offer?.article)
            return ""
        const article = "kloffer-articleID=" + encodeURIComponent(offer.article)
        const category = offer.sourceCategory ? "&kloffer-category=" + encodeURIComponent(offer.sourceCategory) : ""
        return catalog.source + "?" + article + category
    }

    function requestThumbnail(source) {
        if (!source || thumbnailWorkerFailed || thumbnailSources[source] !== undefined || pendingThumbnails.has(source))
            return
        const request = JSON.stringify(source) + "\n"
        pendingThumbnails.set(source, request)
        if (thumbnailWorkerReady)
            thumbnailWorker.write(request)
    }

    function refresh() {
        if (!fetcher.running) {
            status = "Загружаю акции…"
            fetcher.running = true
        }
    }

    FileView {
        id: snapshot
        path: Qt.resolvedUrl("offers.json")
        blockLoading: true
        printErrors: false
    }

    Process {
        id: fetcher
        command: ["python3", Quickshell.shellDir + "/fetch_offers.py", "--store", window.storeId]
        stdout: StdioCollector { id: result }
        stderr: StdioCollector { id: errors }

        onExited: (code, exitStatus) => {
            if (code === 0 && window.setData(result.text)) {
                window.status = ""
            } else {
                window.status = "Не удалось обновить список"
                if (errors.text.trim())
                    console.warn("Kaufland:", errors.text.trim())
            }
        }
    }

    Process {
        id: thumbnailWorker
        command: ["python3", "-B", Quickshell.shellDir + "/prepare_thumbnails.py", Quickshell.cacheDir + "/catalog-thumbnails-v2"]
        stdinEnabled: true
        running: true

        onStarted: {
            window.thumbnailWorkerReady = true
            for (const request of window.pendingThumbnails.values())
                write(request)
        }

        onExited: {
            window.thumbnailWorkerReady = false
            window.thumbnailWorkerFailed = true
            window.pendingThumbnails.clear()
        }

        stdout: SplitParser {
            onRead: message => {
                const result = JSON.parse(message)
                window.pendingThumbnails.delete(result.url)
                window.thumbnailSources = Object.assign({}, window.thumbnailSources, {[result.url]: result.source})
            }
        }
    }

    Component.onCompleted: {
        if (storeId !== "DE5083" || !setData(snapshot.text()) ||
                catalog.end < Qt.formatDate(new Date(), "yyyy-MM-dd"))
            refresh()
    }

    Connections {
        target: Quickshell
        function onLastWindowClosed() { Qt.quit() }
    }

    Shortcut {
        sequences: [StandardKey.Find]
        onActivated: {
            if (window.selectedOffer)
                window.closeOffer()
            search.forceActiveFocus()
        }
    }

    Shortcut {
        sequence: "F5"
        enabled: !window.selectedOffer
        onActivated: window.refresh()
    }

    Shortcut {
        sequence: "Escape"
        onActivated: window.selectedOffer ? window.closeOffer() : Qt.quit()
    }

    Shortcut {
        sequence: "Alt+Left"
        enabled: !!window.selectedOffer
        onActivated: window.closeOffer()
    }

    component Divider: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.surface1
    }

    component Glyph: Text {
        color: Theme.mauve
        font.family: window.iconFont
        font.pixelSize: 16
        Accessible.ignored: true
    }

    ColumnLayout {
        enabled: !window.selectedOffer
        anchors.fill: parent
        anchors.margins: 16
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            spacing: 12

            Glyph {
                text: ""
                font.pixelSize: 21
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: window.catalog ? window.catalog.storeName : "Kaufland"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    color: Theme.text
                }

                Text {
                    Layout.fillWidth: true
                    visible: !!window.catalog
                    text: window.catalog ? window.catalog.address : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    color: Theme.subtext0
                }
            }

            Text {
                text: window.catalog ? OfferFormat.dateRange(window.catalog.start, window.catalog.end) : ""
                font.pixelSize: 13
                color: Theme.subtext1
            }

            CatalogButton {
                text: fetcher.running ? "Обновляю…" : "Обновить"
                enabled: !fetcher.running
                onClicked: window.refresh()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 2
            spacing: 8

            TextField {
                id: search
                Layout.fillWidth: true
                Layout.preferredHeight: 39
                Accessible.name: placeholderText
                placeholderText: "Найти товар…"
                placeholderTextColor: Theme.subtext0
                color: Theme.text
                selectionColor: Theme.mauve
                selectedTextColor: Theme.base
                palette.window: Theme.mantle
                palette.windowText: Theme.text
                palette.highlight: Theme.mauve
                palette.highlightedText: Theme.base
                selectByMouse: true
                leftPadding: 33
                rightPadding: 10
                font.pixelSize: 15
                focus: true

                background: Rectangle {
                    radius: 8
                    color: Theme.mantle
                    border.color: search.activeFocus ? window.selectionBorder : Theme.surface1
                }

                Glyph {
                    anchors.left: parent.left
                    anchors.leftMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.pixelSize: 14
                }

                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onDownPressed: grid.moveCurrentIndexDown()
                onAccepted: window.openOffer(grid.currentItem?.offer)
            }

            ComboBox {
                id: categoryFilter
                Layout.preferredWidth: 176
                Layout.preferredHeight: 39
                Accessible.name: "Категория товара"
                model: window.categories
                font.pixelSize: 13
                palette.window: Theme.mantle
                palette.text: Theme.text
                palette.buttonText: Theme.text
                palette.dark: Theme.subtext0
                palette.mid: Theme.surface1
                palette.midlight: window.selectionFill
                palette.light: window.selectionFill
                palette.highlight: Theme.mauve
                palette.highlightedText: Theme.text
                popup.x: width - popup.width
                popup.width: 264
                popup.height: Math.min(popup.contentItem.implicitHeight, 330)

                background: Rectangle {
                    radius: 8
                    color: categoryFilter.hovered ? Theme.surface0 : Theme.mantle
                    border.color: categoryFilter.visualFocus ? Theme.mauve : Theme.surface1
                }
            }

            CatalogButton {
                id: cardFilter
                Layout.preferredHeight: 39
                text: "XTRA"
                Accessible.name: "Только предложения с картой Kaufland XTRA"
                checkable: true
            }
        }

        Divider {}

        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true

            GridView {
                id: grid

                readonly property int gap: 10
                readonly property int columns: Math.max(1, Math.floor(width / 257))

                anchors.fill: parent
                anchors.rightMargin: -gap
                cellWidth: Math.floor(width / columns)
                cellHeight: 312
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                reuseItems: true
                activeFocusOnTab: true
                keyNavigationEnabled: true
                model: window.shownOffers

                Keys.onReturnPressed: window.openOffer(currentItem?.offer)
                Keys.onEnterPressed: window.openOffer(currentItem?.offer)
                onModelChanged: {
                    currentIndex = count ? 0 : -1
                    positionViewAtBeginning()
                }

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    palette.mid: Theme.overlay1
                    palette.dark: Theme.mauve
                }

                delegate: ItemDelegate {
                    id: tile

                    required property var modelData
                    required property int index
                    readonly property var offer: modelData
                    readonly property bool selected: hovered || visualFocus || ((search.activeFocus || grid.activeFocus) && GridView.isCurrentItem)
                    readonly property string terms: OfferFormat.terms(offer)
                    readonly property string dateNote: offer.from !== window.catalog.start || offer.to !== window.catalog.end
                        ? OfferFormat.dateLabel(offer.from) + " – " + OfferFormat.dateLabel(offer.to) : ""
                    readonly property string note: [dateNote, terms].filter(Boolean).join(" · ")

                    width: grid.cellWidth - grid.gap
                    height: grid.cellHeight - grid.gap
                    padding: 1
                    Accessible.name: offer.name + ", " + OfferFormat.amount(offer.price || offer.cardPrice)
                    Accessible.description: [note, "Открыть карточку товара"].filter(Boolean).join(". ")
                    onClicked: {
                        grid.currentIndex = index
                        window.openOffer(offer)
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onOfferChanged: window.requestThumbnail(offer.image)
                    Component.onCompleted: window.requestThumbnail(offer.image)

                    background: Rectangle {
                        color: tile.selected ? Qt.tint(Theme.surface0, Qt.alpha(Theme.mauve, 0.07)) : Theme.surface0
                        border.color: tile.selected ? window.selectionBorder : Theme.surface1
                        radius: 10
                    }

                    contentItem: Item {
                        Item {
                            id: artwork
                            anchors.top: parent.top
                            width: parent.width
                            height: 174

                            ProductPhoto {
                                anchors.fill: parent
                                anchors.margins: 8
                                productName: tile.offer.name
                                hasPhoto: !!tile.offer.image
                                source: window.thumbnailSources[tile.offer.image] ?? (window.thumbnailWorkerFailed ? tile.offer.image : "")
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 14
                                width: discount.implicitWidth + 12
                                height: discount.implicitHeight + 5
                                radius: 5
                                color: Theme.mantle
                                visible: tile.offer.discount > 0

                                Text {
                                    id: discount
                                    anchors.centerIn: parent
                                    text: "−" + tile.offer.discount + "%"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: Theme.green
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.top: artwork.bottom
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            anchors.topMargin: 7
                            anchors.bottomMargin: 7
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: tile.offer.name
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: tile.offer.unit
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: 12
                                color: Theme.subtext0
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: tile.note
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: 12
                                color: Theme.lavender
                            }

                            Item { Layout.fillHeight: true }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: OfferFormat.amount(tile.offer.price || tile.offer.cardPrice)
                                    font.pixelSize: 23
                                    font.weight: Font.DemiBold
                                    color: tile.offer.price ? Theme.text : Theme.mauve
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text.length > 0
                                    text: OfferFormat.amount(tile.offer.oldPrice)
                                    font.pixelSize: 12
                                    font.strikeout: true
                                    color: Theme.subtext0
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                visible: !!tile.offer.cardPrice
                                text: tile.offer.price ? OfferFormat.amount(tile.offer.cardPrice) + " с XTRA" : "С картой XTRA"
                                font.pixelSize: 12
                                color: Theme.mauve
                            }
                        }
                    }

                    ToolTip {
                        visible: !window.selectedOffer && tile.hovered
                        delay: 850
                        timeout: 5000
                        text: [tile.offer.name, tile.offer.unit, tile.note].filter(Boolean).join("\n")
                        palette.toolTipBase: Theme.mantle
                        palette.toolTipText: Theme.text
                        palette.dark: Theme.surface1
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: grid.count === 0
                text: window.catalog ? "Ничего не найдено"
                    : fetcher.running ? "Загружаю акции…" : "Список акций недоступен"
                color: Theme.subtext0
                font.pixelSize: 15
            }
        }

        Divider {}

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4

            Text {
                Layout.fillWidth: true
                text: {
                    if (window.status)
                        return window.status + (window.catalog && !fetcher.running ? " · показан сохранённый список" : "")
                    return window.catalog ? "Показано " + grid.count + " из " + window.offers.length : ""
                }
                color: Theme.subtext0
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            CatalogButton {
                text: "Сайт Kaufland"
                enabled: !!window.catalog
                onClicked: Qt.openUrlExternally(window.catalog.source)
            }
        }
    }

    Loader {
        id: detail
        anchors.fill: parent
        active: !!window.selectedOffer

        sourceComponent: OfferPage {
            offer: window.selectedOffer
            storeName: window.catalog?.storeName ?? ""
            sourceUrl: window.offerUrl(offer)
            thumbnailSources: window.thumbnailSources
            thumbnailWorkerFailed: window.thumbnailWorkerFailed
            onPhotoNeeded: source => window.requestThumbnail(source)
            onBackRequested: window.closeOffer()
        }

        onLoaded: item.focusBackButton()
    }
}
