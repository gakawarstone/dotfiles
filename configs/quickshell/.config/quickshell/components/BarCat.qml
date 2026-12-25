import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Wayland
import ".."
import "BarCat.js" as Cat

// A cat that lives in the free space of the bar and reacts to the desktop.
Item {
    id: root

    property var pomoState
    property var notificationController

    readonly property real unit: height / 30
    readonly property real speed: 24 * unit
    // Keeps the laptop, cup and notes inside the free space.
    readonly property real margin: canvas.width / 2
    readonly property bool fits: width >= canvas.width

    readonly property bool playing: Mpris.players.values.some(player => player.isPlaying)
    readonly property bool working: (pomoState?.isRunning ?? false) && pomoState.mode === "work"
    readonly property bool resting: (pomoState?.isRunning ?? false) && pomoState.mode === "rest"

    // The cat carries a letter to the middle and shows it for a few seconds.
    property bool delivering: false
    readonly property string activity: delivering ? "letter"
        : working ? "focus"
        : playing ? "music"
        : resting || idle.isIdle ? "sleep"
        : "sit"

    property bool placed: false
    property real position: 0
    property real target: 0
    readonly property bool walking: Math.abs(target - position) > 1
    property bool facingLeft: false
    property real time: 0

    function clampX(x: real): real {
        return Math.max(margin, Math.min(x, width - margin));
    }

    function walkTo(x: real): void {
        target = clampX(x);
        if (walking)
            facingLeft = target < position;
    }

    // The layout settles after creation, so the cat stays in the middle until
    // the first frame and later only stays inside the free space.
    function place(): void {
        if (!fits) {
            delivering = false;
            return;
        }
        position = placed ? clampX(position) : width / 2;
        target = placed ? clampX(target) : position;
    }

    clip: true
    visible: fits
    onWidthChanged: place()
    onFitsChanged: place()
    Component.onCompleted: place()
    onActivityChanged: {
        if (activity !== "letter")
            target = position;
        canvas.requestPaint();
    }

    IdleMonitor {
        id: idle
        timeout: 300
    }

    Connections {
        target: root.notificationController ?? null
        function onReceived() {
            if (!root.fits)
                return;
            root.delivering = true;
            root.walkTo(root.width / 2);
            delivered.stop();
        }
    }

    Timer {
        id: delivered
        interval: 5000
        onTriggered: root.delivering = false
    }

    Timer {
        interval: 6000 + Math.random() * 9000
        running: root.fits && root.activity === "sit" && !root.walking
        onTriggered: {
            const distance = (80 + Math.random() * 320) * (Math.random() < 0.5 ? -1 : 1);
            // Turn around when the wall is closer than the planned walk.
            const inside = root.clampX(root.position + distance) === root.position + distance;
            root.walkTo(root.position + (inside ? distance : -distance));
        }
    }

    Timer {
        id: clock
        // Sleeping and sitting move slowly and need fewer frames.
        interval: root.walking || root.activity === "music" || root.activity === "focus" || root.activity === "letter" ? 40
            : root.activity === "sleep" ? 125 : 80
        running: root.fits
        repeat: true
        onTriggered: {
            root.placed = true;
            root.time += interval / 1000;
            if (root.walking) {
                const step = root.speed * interval / 1000;
                const left = root.target - root.position;
                root.position += Math.max(-step, Math.min(step, left));
            } else if (root.delivering && !delivered.running) {
                delivered.start();
            }
            canvas.requestPaint();
        }
    }

    Canvas {
        id: canvas

        readonly property bool dark: Theme.base.hslLightness < 0.5
        readonly property var colors: ({
            fur: dark ? Theme.mauve : "#a873f0",
            stripe: dark ? "#a985dc" : "#8450cf",
            ear: dark ? Theme.pink : "#f4b3e2",
            muzzle: dark ? Theme.rosewater : "#fdf0ec",
            ink: "#232338",
            nose: "#e0648f",
            headphones: Theme.teal,
            cup: Theme.rosewater,
            coffee: dark ? "#8a5a44" : "#6b4030",
            laptop: dark ? Theme.surface2 : Theme.overlay2,
            laptopBase: dark ? Theme.subtext0 : Theme.overlay0,
            accent: Theme.peach,
            letter: "#f9e2af",
            letterFold: "#8a6d3b",
            noteLeft: Theme.teal,
            noteRight: Theme.pink,
            zzz: Theme.lavender
        })

        x: Math.round(root.position - width / 2)
        width: Math.ceil(66 * root.unit)
        height: root.height
        onColorsChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.translate(width / 2, height - 1.8);
            ctx.scale(root.unit, root.unit);
            Cat.paint(ctx, colors, root.time, root.walking ? "walk" : root.activity, {
                left: root.facingLeft,
                letter: root.delivering,
                headphones: root.playing
            });
        }
    }
}
