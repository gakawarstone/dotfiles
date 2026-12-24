pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// One state for the widgets on all monitors. bins/ipad-screen does the work.
Singleton {
    id: root

    readonly property ShellScreen screen: Quickshell.screens.find(s => s.name === "IPAD") ?? null
    // Capturing an output that Hyprland has already removed is a protocol error
    // that kills the whole shell. ipad-screen can exit before Quickshell sees the
    // removal, so hide the screen from the preview until it is really gone.
    property bool removing: false
    readonly property ShellScreen previewScreen: removing ? null : screen
    property bool installed: false
    property bool streaming: false
    readonly property bool on: screen !== null && streaming
    readonly property bool busy: toggleProcess.running
    property bool turningOn: false
    property string error: ""

    // A check that is already running may have missed the latest change.
    property bool recheck: false

    function refresh(): void {
        if (statusProcess.running) recheck = true;
        else statusProcess.running = true;
    }

    function toggle(): void {
        if (busy) return;
        error = "";
        // Turning it on also restarts Sunshine if only the screen is left.
        turningOn = !on;
        removing = on;
        toggleProcess.running = true;
    }

    onScreenChanged: {
        if (!screen) removing = false;
        refresh();
    }

    Process {
        command: ["sh", "-c", "command -v ipad-screen"]
        running: true
        onExited: exitCode => root.installed = exitCode === 0
    }

    Process {
        id: statusProcess
        command: ["systemctl", "--user", "is-active", "--quiet", "ipad-screen.service"]
        running: true
        onExited: exitCode => root.streaming = exitCode === 0
        onRunningChanged: {
            if (running || !root.recheck) return;
            root.recheck = false;
            Qt.callLater(root.refresh);
        }
    }

    Process {
        id: toggleProcess
        command: ["ipad-screen", root.turningOn ? "on" : "off"]
        stderr: StdioCollector { id: errors }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.error = errors.text.trim() || "ipad-screen: код " + exitCode;
                root.removing = false;
            }
            root.refresh();
        }
    }
}
