import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import ".."

MouseArea {
    id: root
    Layout.fillHeight: true
    implicitWidth: layout.implicitWidth
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    readonly property var wired: Networking.devices.values.find(device =>
        device.type === DeviceType.Wired && device.connected) ?? null
    readonly property var wifiNetwork: {
        for (const device of Networking.devices.values) {
            const network = device.type === DeviceType.Wifi
                ? device.networks.values.find(candidate => candidate.connected) : null
            if (network) return network
        }
        return null
    }
    readonly property bool isEthernet: wired !== null
    readonly property string ssid: isEthernet ? "Ethernet" : wifiNetwork ? wifiNetwork.name || "Connected" : "Disconnected"

    onClicked: {
        const menu = isEthernet ? ethernetPopup : wifiPopup
        menu.visible = !menu.visible
    }
    onIsEthernetChanged: {
        wifiPopup.visible = false
        ethernetPopup.visible = false
    }

    RowLayout {
        id: layout
        anchors.fill: parent
        spacing: 8

        Text {
            text: root.ssid === "Disconnected" ? "󰖪" : (root.isEthernet ? "󰈀" : "󰖩")
            font.pixelSize: 18
            color: root.ssid === "Disconnected" ? Theme.red : (root.isEthernet ? Theme.green : Theme.blue)
            font.family: "MonaspiceKr Nerd Font"
        }

        Text {
            visible: text !== ""
            text: root.isEthernet ? "" : root.ssid
            color: Theme.text
            font.pixelSize: 14
            font.family: "MonaspiceKr Nerd Font"
        }
    }

    WifiPopup {
        id: wifiPopup
        anchorItem: root
    }

    EthernetPopup {
        id: ethernetPopup
        anchorItem: root
    }
}
