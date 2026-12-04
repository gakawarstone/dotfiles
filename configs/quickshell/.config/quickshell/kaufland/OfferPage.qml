import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import "."
import "OfferFormat.js" as OfferFormat

Item {
    id: page

    required property var offer
    required property string storeName
    required property string sourceUrl
    required property var thumbnailSources
    required property bool thumbnailWorkerFailed

    signal backRequested()
    signal photoNeeded(string source)

    property int photoIndex: 0
    readonly property var photos: offer?.images?.length ? offer.images : offer?.image ? [offer.image] : []
    readonly property string photoSource: photos[photoIndex] ?? ""

    function focusBackButton() {
        backButton.forceActiveFocus()
    }

    onPhotoSourceChanged: {
        if (photoSource)
            photoNeeded(photoSource)
    }

    component DetailText: Text {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        font.pixelSize: 14
        color: Theme.subtext1
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
    }

    component PriceSummary: ColumnLayout {
        id: summary

        required property string caption
        required property string price
        property string basePrice: ""
        property string oldPrice: ""
        property int discount: 0
        property bool xtra: false

        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        spacing: 2

        DetailText {
            text: summary.caption
            color: summary.xtra ? Theme.mauve : Theme.subtext1
            font.weight: Font.DemiBold
            font.pixelSize: 13
        }

        DetailText {
            text: OfferFormat.amount(summary.price)
            color: summary.xtra ? Theme.mauve : Theme.text
            font.pixelSize: 34
            font.weight: Font.DemiBold
        }

        RowLayout {
            visible: summary.discount > 0 || summary.oldPrice !== ""
            spacing: 7

            Text {
                visible: summary.oldPrice !== ""
                text: OfferFormat.amount(summary.oldPrice)
                font.pixelSize: 13
                font.strikeout: true
                color: Theme.subtext0
            }

            Text {
                visible: summary.discount > 0
                text: "−" + summary.discount + "%"
                color: Theme.green
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
        }

        DetailText {
            visible: summary.basePrice !== ""
            text: summary.basePrice
            color: Theme.subtext0
            font.pixelSize: 12
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.crust, 0.88)
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        readonly property int padding: width < 640 ? 16 : 22
        width: Math.min(1000, page.width - 32)
        height: Math.min(page.height - 32, chrome.implicitHeight + 2 * padding)
        radius: 16
        color: Theme.mantle
        border.color: Theme.surface1

        ColumnLayout {
            id: chrome

            anchors.fill: parent
            anchors.margins: card.padding
            spacing: 15

            RowLayout {
                Layout.fillWidth: true

                CatalogButton {
                    id: backButton

                    text: "‹ Каталог"
                    Accessible.name: "Вернуться в каталог"
                    onClicked: page.backRequested()
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: page.storeName
                    textFormat: Text.PlainText
                    color: Theme.subtext1
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.surface1
            }

            Flickable {
                id: scroll

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: content.implicitHeight
                Layout.minimumHeight: 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: content.height

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    palette.mid: Theme.overlay1
                    palette.dark: Theme.mauve
                }

                GridLayout {
                    id: content

                    width: scroll.width - 7
                    columns: width >= 710 ? 2 : 1
                    columnSpacing: 24
                    rowSpacing: 18

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: content.width * 0.44
                        Layout.alignment: Qt.AlignTop
                        spacing: 8

                        ProductPhoto {
                            Layout.fillWidth: true
                            Layout.preferredHeight: content.columns === 2 ? 352 : 252
                            radius: 11
                            inset: 18
                            decodeSize: 768
                            productName: page.offer?.name ?? ""
                            hasPhoto: !!page.photoSource
                            source: page.thumbnailSources[page.photoSource] ?? (page.thumbnailWorkerFailed ? page.photoSource : "")
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            visible: page.photos.length > 1
                            spacing: 8

                            CatalogButton {
                                text: "‹"
                                Accessible.name: "Предыдущее фото"
                                enabled: page.photoIndex > 0
                                onClicked: page.photoIndex--
                            }

                            Text {
                                text: (page.photoIndex + 1) + " / " + page.photos.length
                                color: Theme.subtext1
                                font.pixelSize: 13
                            }

                            CatalogButton {
                                text: "›"
                                Accessible.name: "Следующее фото"
                                enabled: page.photoIndex + 1 < page.photos.length
                                onClicked: page.photoIndex++
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: content.width * 0.56
                        Layout.alignment: Qt.AlignTop
                        spacing: 10

                        DetailText {
                            text: page.offer?.categories.join(" · ") ?? ""
                            color: Theme.mauve
                            font.pixelSize: 13
                        }

                        DetailText {
                            text: page.offer?.name ?? ""
                            font.pixelSize: 28
                            font.weight: Font.DemiBold
                            color: Theme.text
                            Accessible.role: Accessible.Heading
                        }

                        DetailText {
                            text: page.offer?.unit ?? ""
                            visible: text !== ""
                            color: Theme.subtext0
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 3
                            implicitHeight: prices.implicitHeight + 28
                            color: Theme.base
                            border.color: Theme.surface1
                            radius: 10

                            GridLayout {
                                id: prices

                                anchors.fill: parent
                                anchors.margins: 14
                                columns: width >= 315 ? 2 : 1
                                columnSpacing: 16
                                rowSpacing: 12

                                PriceSummary {
                                    caption: "По акции"
                                    visible: price !== ""
                                    price: page.offer?.price ?? ""
                                    oldPrice: page.offer?.oldPrice ?? ""
                                    discount: page.offer?.discount ?? 0
                                    basePrice: page.offer?.basePrice ?? ""
                                }

                                PriceSummary {
                                    caption: "С картой XTRA"
                                    visible: price !== ""
                                    xtra: true
                                    price: page.offer?.cardPrice ?? ""
                                    basePrice: page.offer?.cardBasePrice ?? ""
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            columns: 2
                            columnSpacing: 15
                            rowSpacing: 5

                            Text {
                                text: "Срок акции"
                                color: Theme.subtext0
                                font.pixelSize: 13
                            }

                            DetailText {
                                text: page.offer ? OfferFormat.dateRange(page.offer.from, page.offer.to) : ""
                                font.pixelSize: 13
                            }

                            Text {
                                text: "Артикул"
                                visible: !!page.offer?.article
                                color: Theme.subtext0
                                font.pixelSize: 13
                            }

                            DetailText {
                                text: page.offer?.article ?? ""
                                visible: text !== ""
                                font.pixelSize: 13
                            }
                        }

                        DetailText {
                            text: page.offer ? OfferFormat.terms(page.offer) : ""
                            visible: text !== ""
                            color: Theme.lavender
                            font.pixelSize: 13
                        }

                        CatalogButton {
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: 3
                            text: "На сайте Kaufland ↗"
                            enabled: page.sourceUrl !== ""
                            onClicked: Qt.openUrlExternally(page.sourceUrl)
                        }
                    }
                }
            }
        }
    }
}
