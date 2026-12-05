import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Wayland
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    property bool menuOpen: false
    property var adapter: Bluetooth.defaultAdapter
    readonly property bool adapterEnabled: adapter?.enabled ?? false
    readonly property var connectedDevices: adapterEnabled
        ? Bluetooth.devices.values.filter(device => device?.connected)
        : []
    readonly property var connectedDevice: connectedDevices[0] ?? null
    readonly property var deviceBadges: connectedDevices.map(device => ({
        type: root.deviceType(device),
        name: device.name || device.address,
        address: device.address
    })).filter(badge => badge.type !== "")

    onClicked: menuOpen = !menuOpen
    Accessible.role: Accessible.Button
    Accessible.name: root.deviceBadges.length > 0
        ? root.deviceBadges.map(badge => badge.name).join(", ")
        : root.connectedDevice?.name || "Bluetooth"
    Accessible.onPressAction: root.menuOpen = !root.menuOpen

    function deviceType(device): string {
        if (device.icon === "audio-headset" || device.icon === "audio-headphones")
            return "headphones";

        const names = (device.deviceName ?? "") + " " + (device.name ?? "");
        if (/\bxbox\b.*\bcontroller\b/i.test(names))
            return "xbox";
        if (/\bdualsense\b/i.test(names))
            return "dualsense";
        return "";
    }

    RowLayout {
        id: layout
        anchors.fill: parent
        spacing: 8

        Text {
            visible: root.deviceBadges.length === 0
            text: !root.adapterEnabled ? "󰂲" : (root.connectedDevice ? "󰂰" : "󰂯")
            font.pixelSize: 18
            color: !root.adapterEnabled ? Theme.red : (root.connectedDevice ? Theme.blue : Theme.text)
            font.family: "MonaspiceKr Nerd Font"
        }

        Text {
            visible: root.connectedDevice !== null && root.deviceBadges.length === 0
            text: root.connectedDevice?.name ?? ""
            color: Theme.text
            font.pixelSize: 14
            font.family: "MonaspiceKr Nerd Font"
        }

        Repeater {
            model: root.deviceBadges

            Item {
                id: badge
                required property var modelData
                readonly property bool isDualSense: modelData.type === "dualsense"
                readonly property var battery: isDualSense
                    ? UPower.devices.values.find(device => device.ready
                        && device.nativePath.toLowerCase().endsWith(modelData.address.toLowerCase())) ?? null
                    : null
                implicitWidth: 32
                implicitHeight: 28

                Rectangle {
                    width: 29
                    height: parent.height - 1
                    radius: 6
                    color: Theme.surface0
                    border.width: badge.battery && badge.battery.percentage < 0.2 ? 1 : 0
                    border.color: Theme.red

                    Text {
                        anchors.centerIn: parent
                        visible: !badge.isDualSense
                        text: badge.modelData.type === "xbox" ? "󰖺" : "󰋋"
                        font.pixelSize: 18
                        font.family: "MonaspiceKr Nerd Font"
                        color: Theme.text
                    }

                    Loader {
                        anchors.centerIn: parent
                        active: badge.isDualSense
                        sourceComponent: DualSenseIcon {
                            scale: 0.85
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 13
                    height: width
                    radius: width / 2
                    color: Theme.blue
                    border.color: Theme.base

                    Text {
                        anchors.centerIn: parent
                        text: "󰂯"
                        font.pixelSize: 9
                        font.family: "MonaspiceKr Nerd Font"
                        color: Theme.base
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    width: chargeText.implicitWidth + 4
                    height: 12
                    radius: 4
                    color: Theme.green
                    visible: badge.battery?.state === UPowerDeviceState.Charging

                    Text {
                        id: chargeText
                        anchors.centerIn: parent
                        text: badge.battery ? Math.round(badge.battery.percentage * 100) + "%" : ""
                        color: Theme.base
                        font.pixelSize: 9
                        font.family: "MonaspiceKr Nerd Font"
                        font.bold: true
                    }
                }
            }
        }
    }

    BluetoothPopup {
        visible: root.menuOpen
        anchorItem: root
        adapter: root.adapter

        onVisibleChanged: {
            if (!visible) root.menuOpen = false;
        }
    }
}
