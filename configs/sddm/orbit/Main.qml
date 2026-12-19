import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    color: "#1e1e2e"
    readonly property real zoom: Math.min(width / 2000, height / 1125)
    readonly property color ink: "#cdd6f4"
    readonly property color mauve: "#cba6f7"
    readonly property string icons: "file:///usr/share/icons/Adwaita/symbolic/"
    property date now: new Date()
    property bool busy: false
    property string error: ""

    Window.onWindowChanged: {
        if (!Window.window)
            return
        // SDDM creates one window per output. Keep the clock from taking focus.
        if (!primaryScreen) {
            Window.window.flags |= Qt.WindowDoesNotAcceptFocus
            return
        }
        // Wait until SDDM has shown all the windows.
        Qt.callLater(() => {
            root.Window.window?.requestActivate()
            password.forceActiveFocus()
        })
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    function login() {
        if (busy || !account.text.trim() || sessions.currentIndex < 0)
            return
        busy = true
        error = ""
        sddm.login(account.text.trim(), password.text, sessions.currentIndex)
        password.clear()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.error = "Не удалось войти. Проверь пароль и раскладку"
            password.forceActiveFocus()
        }
    }

    component ActionButton: Button {
        required property string glyph
        required property string hint
        width: 66
        height: 66
        padding: 0
        icon.source: root.icons + glyph + "-symbolic.svg"
        icon.width: 33
        icon.height: 33
        icon.color: root.ink
        Accessible.name: hint
        ToolTip.text: hint
        ToolTip.visible: hovered
        ToolTip.delay: 600
        background: Rectangle {
            radius: 21
            color: parent.hovered || parent.visualFocus ? "#45475a" : "transparent"
        }
    }

    Item {
        anchors.centerIn: parent
        scale: root.zoom
        width: root.width / Math.max(.01, scale)
        height: root.height / Math.max(.01, scale)

        OrbitSky {
            anchors.fill: parent
            clockOnly: !primaryScreen
        }

        Column {
            visible: !primaryScreen
            anchors.centerIn: parent
            spacing: 12
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(root.now, "HH:mm")
                font.family: "monospace"
                font.pixelSize: 174
                color: root.mauve
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.locale("ru_RU").toString(root.now, "dddd, d MMMM")
                font.pixelSize: 36
                color: root.ink
            }
        }

        Item {
            visible: primaryScreen
            anchors.fill: parent
            anchors.margins: 38

            Text {
                x: 16
                y: 12
                text: "◷  " + Qt.formatTime(root.now, "HH:mm")
                font.family: "monospace"
                font.pixelSize: 29
                color: root.mauve
            }

            ActionButton {
                anchors.right: parent.right
                width: 148
                glyph: "devices/input-keyboard"
                hint: "Сменить раскладку"
                text: keyboard.layouts[keyboard.currentLayout]?.shortName.toUpperCase() ?? "US"
                font.pixelSize: 28
                palette.buttonText: root.ink
                onClicked: {
                    if (keyboard.layouts.length)
                        keyboard.currentLayout = (keyboard.currentLayout+1) % keyboard.layouts.length
                    password.forceActiveFocus()
                }
            }

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -104
                width: 204
                height: 204
                source: "cat.png"
                mipmap: true
            }

            TextField {
                id: account
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 48
                width: 480
                horizontalAlignment: TextInput.AlignHCenter
                font.pixelSize: 52
                color: "#efebff"
                text: userModel.lastUser || "gws"
                placeholderText: "Логин"
                placeholderTextColor: "#a6adc8"
                selectByMouse: true
                enabled: !root.busy
                background: null
                onAccepted: password.forceActiveFocus()
                onTextEdited: password.clear()
            }

            Rectangle {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 162
                width: 480
                height: 100
                radius: 32
                color: "#181825"
                border.width: 2
                border.color: password.activeFocus ? root.mauve : "#585b70"

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 15
                    glyph: "status/system-lock-screen"
                    hint: "Пароль"
                    icon.color: root.mauve
                    focusPolicy: Qt.NoFocus
                    onClicked: password.forceActiveFocus()
                }

                TextField {
                    id: password
                    anchors.verticalCenter: parent.verticalCenter
                    x: 90
                    width: 280
                    height: 80
                    font.pixelSize: 32
                    font.letterSpacing: 3
                    color: root.ink
                    placeholderText: "Пароль"
                    placeholderTextColor: "#9399b2"
                    echoMode: TextInput.Password
                    passwordMaskDelay: 0
                    background: null
                    focus: primaryScreen
                    enabled: !root.busy
                    onAccepted: root.login()
                    onTextEdited: root.error = ""
                    Keys.onEscapePressed: clear()
                }

                Button {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 76
                    height: 76
                    enabled: !root.busy
                    Accessible.name: "Войти"
                    onClicked: root.login()
                    contentItem: Text {
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.busy ? "…" : "→"
                        color: "#181825"
                        font.pixelSize: 44
                    }
                    background: Rectangle {
                        radius: 23
                        color: parent.hovered || parent.visualFocus ? "#f5c2e7" : root.mauve
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 255
                text: root.error || (keyboard.capsLock ? "Caps Lock" : "")
                color: "#f38ba8"
                font.pixelSize: 24
            }

            ComboBox {
                id: sessions
                anchors.bottom: parent.bottom
                model: sessionModel
                textRole: "name"
                valueRole: "file"
                implicitContentWidthPolicy: ComboBox.WidestText
                font.pixelSize: 27
                palette.text: root.ink
                palette.buttonText: root.ink
                palette.windowText: root.ink
                palette.dark: root.ink
                palette.window: "#181825"
                palette.base: "#181825"
                palette.button: "#181825"
                palette.highlight: "#45475a"
                palette.highlightedText: root.ink
                background: Rectangle {
                    radius: 16
                    color: sessions.hovered || sessions.visualFocus ? "#313244" : "transparent"
                }
                Component.onCompleted: {
                    const hypr = indexOfValue("hyprland.desktop")
                    currentIndex = hypr >= 0 ? hypr : sessionModel.lastIndex
                }
                onActivated: password.forceActiveFocus()
            }

            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 16
                ActionButton {
                    visible: sddm.canSuspend
                    glyph: "status/weather-clear-night"
                    hint: "Сон"
                    onClicked: sddm.suspend()
                }
                ActionButton {
                    visible: sddm.canReboot
                    glyph: "actions/system-reboot"
                    hint: "Перезагрузить"
                    onClicked: sddm.reboot()
                }
                ActionButton {
                    visible: sddm.canPowerOff
                    glyph: "actions/system-shutdown"
                    hint: "Выключить"
                    onClicked: sddm.powerOff()
                }
            }
        }
    }
}
