import QtQuick
import Quickshell.Services.UPower

MouseArea {
    signal connectionRequested(string address)

    required property var device
    readonly property string art: artwork(device)
    readonly property string glyph: ({
        headphones: "󰋋", earbuds: "󱡒", keyboard: "󰥻",
        phone: "󰄜", gamepad: "󰺷", dualsense: "󰺷"
    })[art] ?? "󰂯"
    readonly property string title: (device?.name || device?.address || "")
        .replace(/^(DualSense|Xbox Wireless) (Wireless )?Controller$/i, "$1")
    readonly property real charge: {
        if (!device?.connected) return -1;
        if (device.batteryAvailable) return device.battery;
        if (art === "dualsense") {
            const battery = UPower.devices.values.find(entry => entry.ready
                && entry.nativePath.toLowerCase().endsWith(device.address.toLowerCase()));
            return battery?.percentage ?? -1;
        }
        return -1;
    }

    width: parent.width
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    Accessible.role: Accessible.Button
    Accessible.name: (device?.connected ? "Disconnect " : "Connect ") + title
    Accessible.onPressAction: toggle()
    onClicked: toggle()

    function toggle() {
        if (device.connected) {
            device.disconnect();
        } else {
            connectionRequested(device.address);
            device.connect();
        }
    }

    function artwork(target): string {
        if (!target) return "";
        const names = target.name + " " + target.deviceName;
        if (/\bAirPods\b/i.test(names)) return "earbuds";
        if (/\bDualSense\b/i.test(names)) return "dualsense";
        switch (target.icon) {
        case "audio-headset":
        case "audio-headphones": return "headphones";
        case "input-gaming": return "gamepad";
        case "input-keyboard": return "keyboard";
        case "phone": return "phone";
        default: return "";
        }
    }
}
