import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "."

FloatingWindow {
    id: window

    title: "Parcel Tracker"
    visible: true
    color: Theme.base
    implicitWidth: 900
    implicitHeight: 600
    minimumSize: Qt.size(720, 450)

    property var parcels: []
    property var carriers: []
    property string selectedId: ""
    readonly property var selected: parcels.find(parcel => parcel.id === selectedId) ?? null
    property bool dhlConnected: false
    property bool ready: false
    property var pending: null
    property string failure: ""
    readonly property bool canRefresh: parcels.some(parcel => parcel.canRefresh)

    readonly property string iconFont: "MonaspiceKr Nerd Font"
    readonly property color selectionFill: Qt.tint(Theme.base, Qt.alpha(Theme.mauve, 0.13))
    readonly property color selectionBorder: Qt.tint(Theme.surface1, Qt.alpha(Theme.mauve, 0.44))
    readonly property var statuses: ({
        "": ["Нет статуса", Theme.subtext0],
        NotFound: ["Пока нет данных", Theme.subtext0],
        Update: ["Есть обновление", Theme.blue],
        InfoReceived: ["Оформлена", Theme.lavender],
        InTransit: ["В пути", Theme.blue],
        AvailableForPickup: ["Можно забрать", Theme.teal],
        OutForDelivery: ["У курьера", Theme.peach],
        Delivered: ["Доставлена", Theme.green],
        Returned: ["Возвращена", Theme.yellow],
        DeliveryFailure: ["Не удалось доставить", Theme.red],
        Expired: ["Давно без обновлений", Theme.yellow],
        Exception: ["Проблема с доставкой", Theme.red]
    })

    function statusOf(parcel) {
        return statuses[parcel?.status] ?? statuses[""]
    }

    function dateTime(value: string): string {
        if (!value)
            return ""
        if (value.length === 10)
            return value.slice(8, 10) + "." + value.slice(5, 7) + "." + value.slice(0, 4)
        const date = new Date(value)
        return isNaN(date.getTime()) ? value : Qt.formatDateTime(date, "dd.MM.yyyy · HH:mm")
    }

    function run(request) {
        if (pending)
            return
        pending = request
        if (!editor.visible)
            failure = ""
        worker.running = true
    }

    function refresh(id = "") {
        if (id ? parcels.some(parcel => parcel.id === id && parcel.canRefresh) : canRefresh)
            run({action: "refresh", id: id})
    }

    function openEditor(mode: string) {
        if (!ready || pending)
            return
        editor.mode = mode
        editor.notice = ""
        if (mode === "add" || mode === "edit") {
            const parcel = mode === "edit" ? selected : null
            carrier.currentIndex = Math.max(0, carrier.indexOfValue(parcel?.carrier || ""))
            nameInput.text = parcel?.name || ""
            trackingInput.text = parcel?.number || ""
            postcodeInput.text = parcel?.postcode || ""
        } else if (mode === "dhlKey") {
            keyInput.clear()
        }
        editor.open()
    }

    function showFailure(action: string, message: string) {
        if (editor.visible && action === editor.mode)
            editor.notice = message
        else
            failure = message
    }

    function handleReply(code, message) {
        const action = pending.action
        pending = null
        let response
        try {
            response = JSON.parse(message)
        } catch (error) {
            response = {}
        }

        if (code !== 0 || !Array.isArray(response.parcels)) {
            showFailure(action, response.error || (code === 127
                ? "Для трекера нужен Python 3." : "Не удалось получить данные от трекера."))
            return
        }

        ready = true
        if (response.carriers)
            carriers = response.carriers
        parcels = response.parcels
        dhlConnected = response.dhlConnected
        selectedId = response.selectedId || selected?.id || parcels[0]?.id || ""
        failure = ""

        if (editor.visible && action === editor.mode)
            editor.close()
        if (action === "add")
            parcelList.positionViewAtBeginning()
        if (["list", "add", "edit", "dhlKey"].includes(action))
            Qt.callLater(refresh, response.selectedId || "")
    }

    Process {
        id: worker
        command: ["sh", "-c", 'exec python3 -B "$1"', "sh", Quickshell.shellDir + "/tracking.py"]
        stdinEnabled: true
        stdout: StdioCollector { id: result }
        onStarted: write(JSON.stringify(window.pending) + "\n")
        onExited: (code, exitStatus) => window.handleReply(code, result.text)
    }

    Component.onCompleted: run({action: "list"})

    Connections {
        target: Quickshell
        function onLastWindowClosed() { Qt.quit() }
    }

    Timer {
        interval: 30 * 60 * 1000
        running: window.canRefresh
        repeat: true
        onTriggered: if (!editor.visible) window.refresh()
    }

    Shortcut {
        sequences: [StandardKey.New]
        enabled: !editor.visible
        onActivated: window.openEditor("add")
    }

    Shortcut {
        sequence: "F5"
        enabled: !editor.visible
        onActivated: window.refresh()
    }

    Shortcut {
        sequence: "Escape"
        enabled: !editor.visible
        onActivated: Qt.quit()
    }

    component Caption: Text {
        color: Theme.subtext0
        font.pixelSize: 13
        textFormat: Text.PlainText
    }

    component Heading: Caption {
        color: Theme.text
        font.pixelSize: 16
        font.weight: Font.DemiBold
    }

    component Action: Button {
        id: control
        property bool primary: false
        property color accent: Theme.mauve

        horizontalPadding: 11
        verticalPadding: 8
        font.pixelSize: 13
        font.weight: Font.DemiBold
        hoverEnabled: true

        contentItem: Text {
            text: control.text
            font: control.font
            color: control.enabled ? (control.primary ? control.accent : Theme.text) : Theme.overlay1
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 6
            color: control.down ? Theme.surface1 : control.hovered ? Theme.surface0
                : control.primary && control.enabled ? Qt.tint(Theme.base, Qt.alpha(control.accent, 0.13))
                : Theme.mantle
            border.color: control.visualFocus ? control.accent
                : control.primary && control.enabled ? Qt.alpha(control.accent, 0.5) : Theme.surface1
        }
    }

    component Field: TextField {
        id: field
        Layout.fillWidth: true
        selectByMouse: true
        color: Theme.text
        placeholderTextColor: Theme.overlay2
        selectedTextColor: Theme.base
        selectionColor: Theme.mauve
        font.pixelSize: 14
        padding: 9

        background: Rectangle {
            radius: 6
            color: Theme.mantle
            border.color: field.activeFocus && !field.readOnly ? Theme.mauve : Theme.surface1
        }
    }

    component StatePill: Rectangle {
        id: pill
        required property var stateLabel
        implicitWidth: stateText.implicitWidth + 18
        implicitHeight: stateText.implicitHeight + 8
        radius: 6
        color: Qt.tint(Theme.mantle, Qt.alpha(stateLabel[1], 0.13))

        Caption {
            id: stateText
            anchors.centerIn: parent
            text: pill.stateLabel[0]
            color: pill.stateLabel[1]
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "󰏗"
                font.family: window.iconFont
                font.pixelSize: 23
                color: Theme.mauve
                Accessible.ignored: true
            }

            Heading {
                Layout.fillWidth: true
                text: window.title
                font.pixelSize: 22
            }

            Action {
                text: "DHL API"
                visible: window.dhlConnected || ["express", "post"].includes(window.selected?.carrier)
                enabled: window.ready && !window.pending
                onClicked: window.openEditor("dhlKey")
            }

            Action {
                text: window.pending?.action === "refresh" ? "Обновляю…" : "Обновить"
                enabled: window.canRefresh && !window.pending
                onClicked: window.refresh()
            }

            Action {
                text: "+ Добавить"
                primary: true
                enabled: window.ready && !window.pending
                onClicked: window.openEditor("add")
            }
        }

        RowLayout {
            visible: !!window.failure
            spacing: 10

            Caption {
                Layout.fillWidth: true
                text: window.failure
                color: Theme.peach
                wrapMode: Text.Wrap
            }

            Action {
                visible: !window.ready
                text: "Повторить"
                enabled: !window.pending
                onClicked: window.run({action: "list"})
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 268
                Layout.fillHeight: true
                visible: window.parcels.length > 0
                color: Theme.mantle
                radius: 8
                border.color: Theme.surface1

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: 8
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    ListView {
                        id: parcelList
                        clip: true
                        spacing: 5
                        model: window.parcels

                        delegate: ItemDelegate {
                            id: card
                            required property var modelData
                            readonly property bool selected: modelData.id === window.selectedId
                            width: ListView.view.width
                            padding: 10
                            hoverEnabled: true
                            Accessible.name: (modelData.name || modelData.number) + " · " + modelData.carrierName
                            onClicked: window.selectedId = modelData.id

                            background: Rectangle {
                                radius: 6
                                color: card.selected ? window.selectionFill
                                    : card.hovered ? Theme.surface0 : "transparent"
                                border.color: card.visualFocus ? Theme.mauve
                                    : card.selected ? window.selectionBorder : "transparent"
                            }

                            contentItem: RowLayout {
                                spacing: 10

                                Rectangle {
                                    implicitWidth: 7
                                    implicitHeight: 7
                                    radius: 4
                                    color: window.statusOf(card.modelData)[1]
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Heading {
                                        Layout.fillWidth: true
                                        text: card.modelData.name || card.modelData.number
                                        font.pixelSize: 14
                                        elide: Text.ElideRight
                                    }

                                    Caption {
                                        Layout.fillWidth: true
                                        text: card.modelData.carrierName + " · " + window.statusOf(card.modelData)[0]
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.mantle
                radius: 8
                border.color: Theme.surface1

                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(360, parent.width - 32)
                    spacing: 7
                    visible: !window.selected

                    Heading {
                        Layout.fillWidth: true
                        text: window.ready ? "Список посылок пуст"
                            : window.failure ? "Список недоступен" : "Загружаю посылки…"
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Caption {
                        Layout.fillWidth: true
                        visible: window.ready
                        text: "Добавьте трек-номер, чтобы сохранить посылку."
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    visible: !!window.selected
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Heading {
                                Layout.fillWidth: true
                                text: window.selected?.name || window.selected?.carrierName || ""
                                font.pixelSize: 19
                                elide: Text.ElideRight
                            }

                            Caption {
                                Layout.fillWidth: true
                                visible: !!window.selected?.name
                                text: window.selected?.carrierName || ""
                                elide: Text.ElideRight
                            }
                        }

                        StatePill { stateLabel: window.statusOf(window.selected) }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Field {
                            id: numberOutput
                            readOnly: true
                            text: window.selected?.number || ""
                            Accessible.name: "Трек-номер"
                        }

                        Action {
                            text: "Копировать"
                            onClicked: {
                                numberOutput.selectAll()
                                numberOutput.copy()
                                numberOutput.deselect()
                            }
                        }

                        Action {
                            text: "На сайте"
                            enabled: !!window.selected?.url
                            onClicked: {
                                if (window.selected.copyForWebsite) {
                                    numberOutput.selectAll()
                                    numberOutput.copy()
                                    numberOutput.deselect()
                                }
                                if (!Qt.openUrlExternally(window.selected.url))
                                    window.failure = "Не удалось открыть страницу отслеживания."
                            }
                        }
                    }

                    Caption {
                        Layout.fillWidth: true
                        visible: !!window.selected?.error
                        color: Theme.peach
                        text: window.selected?.error || ""
                        wrapMode: Text.Wrap
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.surface1
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Heading {
                            Layout.fillWidth: true
                            text: "История доставки"
                        }

                        Caption {
                            visible: !!window.selected?.checked
                            text: (window.selected?.cached ? "Сохранено " : "Проверено ")
                                + window.dateTime(window.selected?.checked || "")
                            font.pixelSize: 12
                        }
                    }

                    Caption {
                        Layout.fillWidth: true
                        visible: !window.selected?.events.length && !window.selected?.error
                        text: window.selected?.hint || ""
                        wrapMode: Text.Wrap
                    }

                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                        ListView {
                            clip: true
                            spacing: 4
                            model: window.selected?.events ?? []

                            delegate: RowLayout {
                                id: eventRow
                                required property var modelData
                                width: ListView.view.width - 8
                                spacing: 10

                                Item {
                                    Layout.preferredWidth: 12
                                    Layout.fillHeight: true

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        height: parent.height + 4
                                        width: 1
                                        color: Theme.surface1
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 6
                                        width: 7
                                        height: width
                                        radius: 4
                                        color: Theme.mauve
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3

                                    Caption {
                                        Layout.fillWidth: true
                                        visible: !!text
                                        text: [window.dateTime(eventRow.modelData.time), eventRow.modelData.location]
                                            .filter(value => value).join(" · ")
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 12
                                    }

                                    Caption {
                                        Layout.fillWidth: true
                                        Layout.bottomMargin: 10
                                        text: eventRow.modelData.description
                                        color: Theme.text
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 14
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        spacing: 8

                        Action {
                            text: "Изменить"
                            enabled: !window.pending
                            onClicked: window.openEditor("edit")
                        }

                        Action {
                            text: "Удалить из списка"
                            enabled: !window.pending
                            onClicked: window.openEditor("remove")
                        }
                    }
                }
            }
        }
    }

    Dialog {
        id: editor
        property string mode: "add"
        property string notice: ""
        readonly property bool editingParcel: mode === "add" || mode === "edit"
        readonly property bool saving: !!window.pending && window.pending.action === mode

        anchors.centerIn: parent
        width: 410
        modal: true
        padding: 16
        closePolicy: saving ? Popup.NoAutoClose : Popup.CloseOnEscape
        onOpened: {
            if (mode === "add")
                trackingInput.forceActiveFocus()
            else if (mode === "edit")
                carrier.forceActiveFocus()
            else if (mode === "dhlKey")
                keyInput.forceActiveFocus()
            else
                cancelButton.forceActiveFocus()
        }
        onClosed: keyInput.clear()

        background: Rectangle {
            radius: 9
            color: Theme.base
            border.color: Theme.surface1
        }

        function submit() {
            if (saving || window.pending)
                return
            notice = ""
            if (editingParcel) {
                if (!trackingInput.text.trim()) {
                    notice = "Введите трек-номер."
                    trackingInput.forceActiveFocus()
                    return
                }
                window.run({
                    action: mode,
                    id: window.selectedId,
                    carrier: carrier.currentValue,
                    number: trackingInput.text,
                    name: nameInput.text,
                    postcode: postcodeInput.text
                })
            } else if (mode === "dhlKey") {
                if (keyInput.text.trim())
                    window.run({action: "dhlKey", key: keyInput.text})
            } else {
                window.run({action: "remove", id: window.selectedId})
            }
        }

        contentItem: ColumnLayout {
            spacing: 9

            Heading {
                Layout.fillWidth: true
                text: editor.mode === "add" ? "Добавить посылку"
                    : editor.mode === "edit" ? "Изменить посылку"
                    : editor.mode === "dhlKey" ? "Ключ DHL API" : "Удалить посылку?"
                font.pixelSize: 18
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: editor.editingParcel
                enabled: !editor.saving
                spacing: 8

                Field {
                    id: trackingInput
                    readOnly: editor.mode === "edit"
                    placeholderText: "Трек-номер"
                    Accessible.name: placeholderText
                    onAccepted: editor.submit()
                }

                ComboBox {
                    id: carrier
                    Layout.fillWidth: true
                    model: window.carriers
                    textRole: "name"
                    valueRole: "code"
                    Accessible.name: "Перевозчик"
                    palette.base: Theme.mantle
                    palette.window: Theme.base
                    palette.button: Theme.mantle
                    palette.buttonText: Theme.text
                    palette.highlight: window.selectionFill
                    palette.highlightedText: Theme.mauve
                    palette.text: Theme.text
                    palette.mid: Theme.surface1
                }

                Field {
                    id: nameInput
                    placeholderText: "Название (необязательно)"
                    Accessible.name: placeholderText
                    maximumLength: 80
                    onAccepted: editor.submit()
                }

                Field {
                    id: postcodeInput
                    visible: window.dhlConnected && ["dhl", "express", "post"].includes(carrier.currentValue)
                    placeholderText: "Почтовый индекс получателя (если нужен)"
                    Accessible.name: placeholderText
                    maximumLength: 12
                    onAccepted: editor.submit()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: editor.mode === "dhlKey"
                enabled: !editor.saving
                spacing: 8

                Caption {
                    Layout.fillWidth: true
                    text: "Ключ Shipment Tracking – Unified добавляет обновления DHL Express и Deutsche Post. С ключом DHL Paket тоже использует этот API."
                    wrapMode: Text.Wrap
                }

                Field {
                    id: keyInput
                    placeholderText: window.dhlConnected ? "Новый ключ API" : "Ключ API"
                    Accessible.name: placeholderText
                    echoMode: TextInput.Password
                    maximumLength: 512
                    onAccepted: editor.submit()
                }

                Action {
                    text: "Открыть портал DHL"
                    onClicked: Qt.openUrlExternally("https://developer.dhl.com/api-reference/shipment-tracking")
                }
            }

            Caption {
                Layout.fillWidth: true
                visible: editor.mode === "remove"
                text: window.selected?.name || window.selected?.number || ""
                wrapMode: Text.Wrap
            }

            Caption {
                Layout.fillWidth: true
                visible: !!editor.notice
                color: Theme.peach
                text: editor.notice
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 8

                Action {
                    visible: editor.mode === "dhlKey" && window.dhlConnected
                    text: "Отключить"
                    enabled: !window.pending
                    onClicked: window.run({action: "dhlKey", key: ""})
                }

                Item { Layout.fillWidth: true }

                Action {
                    id: cancelButton
                    text: "Отмена"
                    enabled: !editor.saving
                    onClicked: editor.close()
                }

                Action {
                    primary: true
                    accent: editor.mode === "remove" ? Theme.red : Theme.mauve
                    text: editor.saving ? "Сохраняю…" : editor.mode === "remove" ? "Удалить" : "Сохранить"
                    enabled: !window.pending && (editor.mode !== "dhlKey" || !!keyInput.text.trim())
                    onClicked: editor.submit()
                }
            }
        }
    }
}
