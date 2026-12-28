pragma ComponentBehavior: Bound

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
    readonly property real speed: (running ? 85 : 24) * unit
    // Keeps the laptop, cup and notes inside the free space.
    readonly property real margin: canvas.width / 2
    readonly property bool fits: width >= canvas.width

    readonly property bool playing: Mpris.players.values.some(player => player.isPlaying)
    readonly property bool working: (pomoState?.isRunning ?? false) && pomoState.mode === "work"
    readonly property bool resting: (pomoState?.isRunning ?? false) && pomoState.mode === "rest"

    readonly property bool coding: /t3code/i.test(ToplevelManager.activeToplevel?.appId ?? "")

    // The cat carries a letter to the middle and shows it for a few seconds.
    property bool delivering: false
    readonly property string activity: delivering ? "letter"
        : coding && !idle.isIdle ? "agent"
        : working ? "focus"
        : playing ? "music"
        : resting || idle.isIdle ? "sleep"
        : "sit"

    // Continue the rotation even across short visits to T3 Code.
    property string agentScene: ""
    function nextScene(): void {
        const scenes = Object.keys(Cat.sceneDurations);
        agentScene = scenes[(scenes.indexOf(agentScene) + 1) % scenes.length];
    }

    // What the cat does between walks when nothing else happens.
    property string trick: ""
    property string lastTrick: ""
    readonly property string pose: walking ? (running ? "run" : "walk")
        : activity === "agent" ? agentScene
        : activity === "sit" && trick ? trick : activity

    property bool placed: false
    property real position: 0
    property real target: 0
    readonly property bool walking: Math.abs(target - position) > 1
    property bool facingLeft: false
    property bool running: false
    property real time: 0
    property real poseStart: 0

    function clampX(x: real): real {
        return Math.max(margin, Math.min(x, width - margin));
    }

    function walkTo(x: real, run: bool): void {
        running = run;
        target = clampX(x);
        if (walking)
            facingLeft = target < position;
    }

    function wander(run: bool): void {
        const distance = (run ? 250 + Math.random() * 450 : 80 + Math.random() * 320) * (Math.random() < 0.5 ? -1 : 1);
        // Turn around when the wall is closer than the planned walk.
        const inside = clampX(position + distance) === position + distance;
        walkTo(position + (inside ? distance : -distance), run);
    }

    function startTrick(): void {
        // Walking stays the most common, and nothing else repeats in a row.
        const choices = ["walk", "walk", "walk", "run", ...Object.keys(Cat.durations)]
            .filter(name => name === "walk" || name !== lastTrick);
        const next = choices[Math.floor(Math.random() * choices.length)];
        lastTrick = next;
        if (next === "walk" || next === "run")
            wander(next === "run");
        else
            trick = next;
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
    onPoseChanged: poseStart = time
    onActivityChanged: {
        if (activity === "agent")
            nextScene();
        trick = "";
        if (activity !== "letter")
            target = position;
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
            root.walkTo(root.width / 2, false);
            delivered.stop();
        }
    }

    Timer {
        id: delivered
        interval: 5000
        onTriggered: root.delivering = false
    }

    Timer {
        interval: 6000
        running: root.fits && root.activity === "sit" && !root.walking && !root.trick
        onTriggered: {
            root.startTrick();
            interval = 3000 + Math.random() * 6000;
        }
    }

    Timer {
        id: clock
        // Slow poses need fewer frames.
        interval: ({ sleep: 125, loaf: 125, sit: 80 })[root.pose] ?? 40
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
            if (root.activity === "agent" && root.time - root.poseStart >= Cat.sceneDurations[root.pose])
                root.nextScene();
            if (root.trick && root.time - root.poseStart >= Cat.durations[root.trick])
                root.trick = "";
            canvas.advance();
        }
    }

    Item {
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
            codex: "#82aaff",
            codexShade: "#5876f2",
            codexScreen: "#262b63",
            codexEye: "#9ff3ee",
            clawd: "#d97757",
            doll: dark ? "#e6e1ee" : "#ddd5ea",
            dollShade: dark ? "#b5abc6" : "#9a8cb3",
            success: dark ? Theme.green : "#7bd88f",
            yarn: Theme.red,
            yarnThread: dark ? Theme.maroon : "#f2a0b0",
            letter: "#f9e2af",
            letterFold: "#8a6d3b",
            noteLeft: Theme.teal,
            noteRight: Theme.pink,
            zzz: Theme.lavender
        })

        x: Math.round(root.position - width / 2)
        width: Math.ceil(66 * root.unit)
        height: root.height
        clip: true

        // Keep the outgoing frame frozen. Only the live canvas repaints.
        property var live: first
        property var previous: second
        property real blend: 1
        readonly property real headX: previous.headX * (1 - blend) + live.headX * blend
        readonly property real headY: previous.headY * (1 - blend) + live.headY * blend

        NumberAnimation on blend {
            id: transition
            running: false
            from: 0
            to: 1
            duration: 320
            easing.type: Easing.InOutQuad
        }

        function advance(): void {
            const pose = root.pose;
            const left = root.facingLeft;
            const letter = pose === "walk" && root.delivering;
            const headphones = (root.activity === "agent" || pose === "focus") && root.playing;
            if (live.pose !== pose || live.facingLeft !== left || live.letter !== letter || live.headphones !== headphones) {
                // Coalesce rapid changes without replacing a visible frame.
                if (transition.running)
                    return;
                if (live.pose) {
                    const next = previous;
                    previous = live;
                    live = next;
                    transition.start();
                }
                live.pose = pose;
                live.facingLeft = left;
                live.letter = letter;
                live.headphones = headphones;
            }
            live.time = root.time;
            live.age = root.time - root.poseStart;
            live.requestPaint();
        }

        component Frame: Canvas {
            property string pose: ""
            property bool facingLeft: false
            property bool letter: false
            property bool headphones: false
            property real time: 0
            property real age: 0
            readonly property real headX: Cat.headX(pose, facingLeft)
            readonly property real headY: pose === "sleep" ? -7 : pose === "loaf" ? -14 : -16.4

            width: canvas.width
            height: canvas.height
            x: (canvas.headX - headX) * root.unit
            y: (canvas.headY - headY) * root.unit
            opacity: canvas.live === this ? canvas.blend : 1 - canvas.blend
            onPaint: {
                if (!pose)
                    return;
                const ctx = getContext("2d");
                ctx.reset();
                ctx.translate(width / 2, height - 1.8);
                ctx.scale(root.unit, root.unit);
                Cat.paint(ctx, canvas.colors, time, pose, age, { left: facingLeft, letter, headphones });
            }
        }

        Frame { id: first }
        Frame { id: second }
    }
}
