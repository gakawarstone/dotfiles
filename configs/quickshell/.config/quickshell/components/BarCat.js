.pragma library

// Units: the bar is 30 high, and y = 0 is the cat's feet.
let g, C;
const { sin, cos, PI, abs, max, min } = Math;

// Length in seconds of the things the cat does between walks.
const durations = {
    wash: 6, stretch: 3.6, loaf: 14, yarn: 8.4, butterfly: 11.4,
    wave: 3.2, knead: 5, laser: 7.2
};

const sceneDurations = { agent: 11, ball: 8, rope: 9, orbs: 11 };

function el(x, y, rx, ry, color) {
    g.fillStyle = color;
    g.beginPath();
    g.ellipse(x - rx, y - ry, 2 * rx, 2 * ry);
    g.fill();
}

function box(x, y, w, h, r, color) {
    g.fillStyle = color;
    g.beginPath();
    g.roundedRect(x, y, w, h, r, r);
    g.fill();
}

function stroke(color, width) {
    g.strokeStyle = color;
    g.lineWidth = width;
    g.lineCap = g.lineJoin = "round";
    g.stroke();
}

function line(points, color, width) {
    g.beginPath();
    points.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y));
    stroke(color, width);
}

function shape(d, fill, outline, width) {
    g.beginPath();
    g.path = d;
    if (fill) {
        g.fillStyle = fill;
        g.fill();
    }
    if (outline)
        stroke(outline, width);
}

function at(x, y, angle, draw, flip) {
    g.save();
    g.translate(x, y);
    g.rotate(angle);
    g.scale(flip ? -1 : 1, 1);
    draw();
    g.restore();
}

function letter(x, y) {
    box(x - 6, y - 4, 12, 8.5, 1.5, C.letter);
    line([[x - 5, y - 3], [x, y + 1], [x + 5, y - 3]], C.letterFold, 1.1);
}

function eye(x, o) {
    if (o.shut) {
        shape(`M${x - 1.8},0.2 Q${x},${o.happy ? -2.2 : 2.2} ${x + 1.8},0.2`, null, C.ink, 1.2);
        return;
    }
    const look = (o.look || 0) * 0.6;
    el(x + look, -0.1, 1.7, 2.1, C.ink);
    el(x + look + 0.6, -0.9, 0.65, 0.65, "#ffffff");
}

function head(o) {
    for (const side of [-1, 1]) {
        at(side * 5.6, -4.2, side < 0 ? -(o.ear || 0) : 0, () => {
            shape("M-3.8,1.5 L1,-6.2 Q1.9,-7.2 2.5,-5.8 L4,3 Z", C.fur);
            shape("M-1.7,0.5 L1.1,-4.3 L2.4,1.5 Z", C.ear);
        }, side < 0);
    }
    shape("M-10,0.8 C-10,-4.6 -6,-6.6 0,-6.6 C6,-6.6 10,-4.6 10,0.8 C10,5.6 5.6,7.2 0,7.2 C-5.6,7.2 -10,5.6 -10,0.8 Z", C.fur);
    line([[-1.9, -5.6], [-1.7, -3.2]], C.stripe, 1.1);
    line([[0, -5.6], [0, -3.7]], C.stripe, 1.1);
    line([[1.9, -5.6], [1.7, -3.2]], C.stripe, 1.1);
    el(-1.7, 3.5, 2.5, 2, C.muzzle);
    el(1.7, 3.5, 2.5, 2, C.muzzle);
    eye(-4.6, o);
    eye(4.6, o);
    el(-7.4, 2.9, 1.4, 0.8, C.ear);
    el(7.4, 2.9, 1.4, 0.8, C.ear);
    shape("M-1.1,1.7 L1.1,1.7 L0,2.9 Z", C.nose);
    if (o.yawn > 0.1) {
        el(0, 4.5, 1.9, 1.9 * o.yawn, C.ink);
        el(0, 4.5 + 0.8 * o.yawn, 1.2, 0.9 * o.yawn, C.nose);
    } else {
        shape("M-1.7,3.6 Q-0.8,4.7 0,3.5 Q0.8,4.7 1.7,3.6", null, C.ink, 0.75);
    }
    if (o.tongue)
        el(0.6, 4.9, 1.1, 1.3, C.nose);
    if (o.glasses) {
        for (const x of [-4.4, 4.4]) {
            g.beginPath();
            g.arc(x, 0, 3.2, 0, 2 * PI);
            stroke(C.glasses, 1);
        }
        line([[-1.2, -0.4], [1.2, -0.4]], C.glasses, 1);
    }
    if (o.headphones) {
        g.beginPath();
        g.arc(0, 0.6, 9.8, PI * 1.08, PI * 1.92);
        stroke(C.headphones, 1.7);
        box(-11.6, -2.4, 3.6, 6.4, 1.7, C.headphones);
        box(8, -2.4, 3.6, 6.4, 1.7, C.headphones);
    }
    if (o.letter)
        letter(0, 7);
}

function sit(t, o) {
    const swing = sin(t * 2.2) * 2;
    at(0, 0, 0, () => shape(`M5,-2.2 C12,-1 14.5,-5 ${12.5 + swing * 0.4},-9.5 Q${12 + swing},-12 ${14 + swing},-13`,
        null, C.stripe, 3), o.typing || o.mirrored);
    shape("M-6.6,-1.2 C-8,-7 -5,-12 0,-12 C5,-12 8,-7 6.6,-1.2 C5,0.2 -5,0.2 -6.6,-1.2 Z", C.fur);
    el(0, -5.4, 3.4, 4.6, C.muzzle);
    const step = o.step || 0;
    el(-3.6, -1.3 - max(0, step), 2.3, 1.5, C.muzzle);
    if (!o.typing && !o.paw && !o.forepaw)
        el(3.6, -1.3 - max(0, -step), 2.3, 1.5, C.muzzle);
    at(o.sway || 0, -16.4 + abs(o.sway || 0), (o.sway || 0) * 0.12 + (o.tilt || 0), () => head(o));
    if (o.forepaw) {
        const [x, y] = o.forepaw;
        // Keep the foreleg tucked against the chest as the paw lifts.
        const dx = x - 4, dy = y + 6;
        at(4 + dx / 2, -6 + dy / 2, Math.atan2(dy, dx), () =>
            el(0, 0, Math.hypot(dx, dy) / 2 + 1.5, 2.1, C.fur));
        el(x, y, 2.4, 1.6 + 0.6 * (o.wave || 0), C.muzzle);
        if (o.wave) {
            el(x, y + 0.5, 1.1 * o.wave, 0.8 * o.wave, C.ear);
            for (const toe of [-1, 0, 1])
                el(x + toe * 1.2, y - 1 + abs(toe) * 0.5, 0.45 * o.wave, 0.5 * o.wave, C.ear);
        }
    }
    if (o.paw) {
        const [x, y] = o.paw;
        // Bend the elbow below the shoulder and shade only the underside.
        const lift = max(0, min(1, (-y - 2) / 8));
        const elbowX = (4 + x) / 2 + lift * 4;
        const elbowY = min(-3, y + 3 + lift * 6);
        const arm = `M4,-6.6 Q${elbowX},${elbowY} ${x},${y}`;
        at(0, 0.6, 0, () => shape(arm, null, C.stripe, 3.6));
        shape(arm, null, C.fur, 3.8);
        el(x, y, 2.3, 1.8, C.muzzle);
    }
}

function walk(t, o) {
    const phase = t * (o.run ? 15 : 9);
    const stride = o.run ? 4.6 : 2.6;
    const bob = abs(sin(phase)) * (o.run ? 2 : 0.7);
    const curl = sin(t * 4);
    if (o.run) {
        shape(`M-10,${-9 - bob} C-14,${-11 - bob} -17,${-9 + curl} -21,${-12 + curl * 2}`, null, C.stripe, 2.9);
        for (let i = 0; i < 3; i++) {
            const k = (t * 2.2 + i / 3) % 1;
            g.globalAlpha = 0.6 * (1 - k);
            el(-13 - k * 15, -1.5 - k * 3, 1 + k * 1.6, 1 + k * 1.6, C.zzz);
        }
        g.globalAlpha = 1;
    } else {
        shape(`M-10,-9 C-14,-10 -15,-14 ${-14 + curl},-17.5 Q-13.5,-20 ${-11 + curl * 1.4},-20`, null, C.stripe, 2.9);
    }
    for (const [x, offset, color] of [[-7, 0, C.stripe], [5, PI, C.stripe], [-4, PI, C.fur], [8, 0, C.fur]]) {
        const footX = x + sin(phase + offset) * stride;
        const footY = -1.3 - max(0, cos(phase + offset)) * 1.8;
        line([[x, -6], [footX, footY]], color, 3.2);
        el(footX + 0.5, footY + 0.1, 1.9, 1.3, C.muzzle);
    }
    at(0, -bob, 0, () => {
        shape("M-11,-9 C-11,-14 -6,-13.6 0,-13.2 C7,-13 11,-12 11,-8 C11,-4 7,-3.6 0,-3.6 C-7,-3.6 -11,-4 -11,-9 Z", C.fur);
        for (const x of [-5.5, -2.5, 0.5])
            line([[x, -12.6], [x + 0.4, -9.6]], C.stripe, 1.3);
        at(10, -15.6, sin(phase) * 0.03, () => {
            g.scale(0.94, 0.94);
            head(o);
        });
    });
}

function sleep(t) {
    const breath = sin(t * 1.8) * 0.45;
    const top = -13 - breath;
    shape(`M-13,-4.5 C-13,${top + 2} -6,${top} 2,${top} C10,${top} 14,-9 14,-4.5 C14,-1 11,0 1,0 C-9,0 -13,-1 -13,-4.5 Z`, C.fur);
    for (const x of [2.5, 5.5, 8.5])
        line([[x, top + 0.6 + (x - 2.5) * 0.17], [x + 0.7, top + 3.6]], C.stripe, 1.3);
    shape("M12.5,-3.5 C12,0.2 5,-0.6 1,-1.8", null, C.stripe, 3);
    at(-5.5, -7 + breath * 0.4, -0.07, () => head({ shut: true, ear: t % 4 < 0.25 ? 0.25 : 0 }));
    for (let i = 0; i < 3; i++) {
        const k = (t * 0.35 + i / 3) % 1;
        const size = 2 + k * 2.5;
        const x = 6 + k * 14;
        const y = -15.6 - k * 10;
        g.globalAlpha = sin(k * PI);
        line([[x, y], [x + size, y], [x, y + size], [x + size, y + size]], C.zzz, 1.1);
    }
    g.globalAlpha = 1;
}

function notes(t) {
    for (const [i, side] of [[0, -1], [1, 1]]) {
        const k = (t * 0.45 + i / 2) % 1;
        const x = side * (17 + k * 6);
        const y = -9.6 - k * 13;
        const color = i ? C.noteRight : C.noteLeft;
        g.globalAlpha = sin(k * PI);
        el(x, y, 1.9, 1.5, color);
        line([[x + 1.5, y], [x + 1.5, y - 6], [x + 4, y - 5]], color, 1.1);
    }
    g.globalAlpha = 1;
}

function desk(t) {
    box(2, -8.6, 14, 8, 1.2, C.laptop);
    el(9, -4.6, 1.3, 1.3, C.accent);
    box(0, -1.2, 18, 1.6, 0.8, C.laptopBase);
    const paw = -3.2 - max(0, sin(t * 15)) * 1.8;
    line([[-4, -6.6], [2, paw]], C.stripe, 3.4);
    el(3, paw + 0.2, 2, 1.5, C.muzzle);

    g.globalAlpha = 0.7;
    for (const x of [23.6, 26.4]) {
        const bend = 1.5 * sin(t * 2 + x);
        shape(`M${x},-8 Q${x + bend},-10 ${x},-11.5 Q${x - bend},-13 ${x},-14.5`, null, C.laptopBase, 0.9);
    }
    g.globalAlpha = 1;
    g.beginPath();
    g.arc(28.8, -3.7, 1.8, -1.5, 1.5);
    stroke(C.cup, 1.3);
    shape("M21,-6.5 L29,-6.5 L29,-3.5 Q29,0 26,0 L24,0 Q21,0 21,-3.5 Z", C.cup);
    el(25, -6.4, 4, 1, C.coffee);
}

// Rises from 0 to 1, holds, and falls back at the end of the pose.
function envelope(age, length, ramp) {
    const k = max(0, min(1, age / ramp, (length - age) / ramp));
    return k * k * (3 - 2 * k);
}

function wave(t, age) {
    const lift = envelope(age, durations.wave, 0.6);
    const swing = sin(age * 6);
    sit(t, {
        shut: lift > 0.8, happy: true, sway: 0.6 * lift, wave: lift, mirrored: true,
        forepaw: [3.6 + lift * (3.5 + cos(age * 6)), -1.3 - lift * (7.4 + 1.7 * swing)]
    });
}

function knead(t, age) {
    const press = envelope(age, durations.knead, 0.6);
    const step = sin(age * 8) * press;
    sit(t, { shut: press > 0.5, happy: true, sway: step, step: 3 * step });
}

function laser(t, age) {
    // The dot pauses just within reach, then escapes as the paw lands.
    const phase = age % 2.4;
    const reach = envelope(phase, 1.4, 0.45);
    const tap = envelope(phase - 0.65, 0.65, 0.24);
    const x = 26 - 16 * reach + 2 * sin(age * 5) + 10 * tap;
    const y = -3 - (1 - reach) * (6 + 4 * sin(age * 4));
    el(x, y, 2.4, 2.4, C.yarn);
    el(x, y, 1, 1, C.letter);
    sit(t, {
        mirrored: true, look: 1.5, sway: 1.2 * reach, ear: 0.25 * tap,
        forepaw: [3.6 + 2.5 * reach + 4 * tap, -1.3 - 4.5 * reach + 4 * tap]
    });
}

function wash(t, age) {
    // Licks the paw, then wipes the ear with it.
    const wipe = age % 3 > 1.5;
    const move = sin(t * (wipe ? 7 : 10));
    sit(t, wipe
        ? { shut: true, happy: true, tilt: 0.12, paw: [8 + move * 0.8, -18.5 + move * 2.6] }
        : { shut: true, tongue: move > -0.3, tilt: 0.1, paw: [2.6, -10 + move * 0.8] });
}

function stretch(t, age) {
    const s = envelope(age, durations.stretch, 0.9);
    const front = -s * 5;
    const curl = sin(t * 3);
    shape(`M-10,-10 C-14,${-12 - s * 3} -15,-17 ${-13 + curl},-21`, null, C.stripe, 2.9);
    for (const [x, color] of [[-7, C.stripe], [-4, C.fur]]) {
        line([[x, -6], [x, -1.3]], color, 3.2);
        el(x + 0.5, -1.2, 1.9, 1.3, C.muzzle);
    }
    for (const [x, color] of [[5, C.stripe], [8, C.fur]]) {
        line([[x, -6 - front * 0.6], [x + s * 9, -1.5]], color, 3.2);
        el(x + 0.5 + s * 9, -1.2, 1.9, 1.3, C.muzzle);
    }
    shape(`M-11,-9 C-11,${-14 - s} -6,${-13.6 - s} 0,${-13.2 - front * 0.4} C7,${-13 - front} 11,${-12 - front} 11,${-8 - front} `
        + `C11,${-4 - front * 0.6} 7,${-3.6 - front * 0.4} 0,-3.6 C-7,-3.6 -11,-4 -11,-9 Z`, C.fur);
    for (const [x, drop] of [[-5.5, 0.2], [-2.5, 1.5], [0.5, 3]])
        line([[x, -12.6 + s * drop], [x + 0.4, -9.6 + s * drop]], C.stripe, 1.3);
    at(10 + s, -15.6 - front * 1.2, -0.12 * s, () => {
        g.scale(0.94, 0.94);
        head({ shut: s > 0.3, yawn: s, ear: s * 0.3 });
    });
}

function loaf(t) {
    const breath = sin(t * 1.8) * 0.4;
    shape(`M-12,-4 C-12.5,${-11 - breath} -7,${-12.5 - breath} 0,${-12.5 - breath} C7,${-12.5 - breath} 12.5,${-11 - breath} 12,-4 C12,-0.5 9,0 0,0 C-9,0 -12,-0.5 -12,-4 Z`, C.fur);
    el(0, -3.4, 5.5, 2.6, C.muzzle);
    shape(`M11,-2 C8,0.4 2,-0.2 ${-2 + sin(t * 2)},-1.4`, null, C.stripe, 3);
    // Slow blinks.
    at(0, -14 - breath * 0.6, 0, () => head({ shut: t % 5 > 1.6, happy: true }));
    const k = (t * 0.3) % 1;
    g.globalAlpha = sin(k * PI);
    at(14 + sin(k * 7), -13 - k * 10, 0, () =>
        shape("M0,2.4 C-5,-1 -2,-3.6 0,-1.2 C2,-3.6 5,-1 0,2.4 Z", C.nose));
    g.globalAlpha = 1;
}

function yarn(t, age) {
    // The ball rolls away and comes back to the paw.
    const roll = abs(sin(age * 1.5));
    const x = 13 + roll * 14;
    const hit = max(0, 1 - roll * 3);
    shape(`M0,-0.6 Q${x * 0.4},${-1.6 - roll} ${x * 0.7},-0.6 T${x},-1`, null, C.yarnThread, 0.9);
    at(-9, 0, 0, () => sit(t, { look: 1, ear: hit * 0.2, tilt: 0.06, paw: [8 + hit * 6, -2 - (1 - hit) * 3.5] }));
    at(x, -4.6, roll * 6, () => {
        el(0, 0, 4.6, 4.6, C.yarn);
        shape("M-3.6,-1.6 Q0,-3.6 3.4,-2 M-4,0.6 Q0,-1.6 4,0.4 M-3,2.8 Q0,0.8 3.2,2.6", null, C.yarnThread, 0.9);
    });
}

function butterfly(t, age) {
    const x = sin(age * 1.1) * 21;
    const y = -21 + sin(age * 3.1) * 3.5;
    const near = max(0, 1 - abs(x - 14) / 7);
    sit(t, {
        look: max(-1.6, min(1.6, x / 9)),
        tilt: x * 0.006,
        paw: near > 0 ? [5 + near * 6, -4 - near * 11] : null
    });
    const flap = 0.35 + abs(sin(t * 11)) * 0.65;
    at(x, y, 0.2, () => {
        for (const side of [-1, 1]) {
            el(side * 2 * flap, -1.2, 2 * flap, 2.1, C.noteLeft);
            el(side * 1.6 * flap, 1.5, 1.5 * flap, 1.5, C.accent);
        }
        line([[0, -1.8], [0, 2]], C.zzz, 0.9);
    });
}

function robot(t, o) {
    const jump = o.done ? abs(sin(t * 7)) * 3.5 : 0;
    const tap = o.typing ? sin(t * 14) : 0;
    at(0, -jump, 0, () => {
        line([[-2, -3], [-2, -0.8]], C.laptopBase, 1.6);
        line([[2, -3], [2, -0.8]], C.laptopBase, 1.6);
        box(-3.6, -8, 7.2, 5.6, 1.6, C.robot);
        el(0, -5.2, 1.1, 1.1, o.done ? C.success : C.accent);
        // The arms type on the terminal, and go up when the task is done.
        line([[3.4, -6.4], [6.4, o.hand ?? (o.done ? -11 : -6 + tap)]], C.laptopBase, 1.4);
        line([[-3.4, -6.4], o.done ? [-6.4, -11] : o.typing ? [5.2, -4.4 - tap] : [-4.6, -3.6]], C.laptopBase, 1.4);
        line([[0, -15.5], [0, -18]], C.laptopBase, 1);
        el(0, -18.4, 1.3, 1.3, o.typing && t % 0.8 < 0.4 ? C.accent : C.success);
        box(-5, -16, 10, 7.4, 2.4, C.robot);
        box(-3.8, -14.6, 7.6, 4.4, 1.7, C.ink);
        const look = o.typing || o.hand !== undefined ? 0.7 : o.done ? 0 : -0.7;
        for (const x of [-1.7, 1.7]) {
            if (o.done)
                shape(`M${x - 1},-12 Q${x},-13.8 ${x + 1},-12`, null, C.success, 0.9);
            else
                el(x + look, -12.4, 0.8, 1.1, C.noteLeft);
        }
    });
}

// Claude's mascot: a wide block with square eyes, stub arms and four legs.
function clawd(t, hand) {
    for (const x of [-6.4, -3.8, 0.4, 3])
        box(x, -4, 1.5, 4, 0.2, C.clawd);
    box(-8.4, -9, 2.4, 2.8, 0.3, C.clawd);
    box(4, hand - 1.3, 3, 2.8, 0.3, C.clawd);
    box(-7, -14, 12, 10.8, 0.5, C.clawd);
    const shut = t % 3.1 > 2.95;
    for (const x of [-3.8, 1.6])
        box(x, shut ? -9.8 : -11, 1.5, shut ? 0.7 : 2.8, 0.1, C.ink);
}

function terminal(age, o) {
    box(11, -23, 21, 20, 2, C.laptopBase);
    box(12, -20, 19, 16, 1.2, C.ink);
    [C.nose, C.letter, C.success].forEach((color, i) => el(13.4 + i * 2.6, -21.5, 0.8, 0.8, color));
    box(18, -3, 7, 3, 0.6, C.laptopBase);
    if (o.done) {
        const k = min(1, o.done * 3);
        line([[16.5, -12], [20, -8.5], [20 + 6.5 * k, -8.5 - 7 * k]], C.success, 2.2);
    } else if (o.typing) {
        // Four lines fit, and older ones scroll up.
        const widths = [9, 13, 6, 11, 14, 8, 10, 5, 12];
        const written = o.typing * 1.5;
        const last = Math.floor(written);
        for (let row = max(0, last - 3); row <= last; row++) {
            const y = -17.8 + (row - max(0, last - 3)) * 3.7;
            const indent = row % 3 ? 2 : 0;
            const size = widths[row % widths.length] * (row < last ? 1 : written - last);
            const color = [C.noteRight, C.noteLeft, C.accent, C.robot][row % 4];
            line([[14 + indent, y], [14 + indent + size, y]], color, 1.5);
        }
    } else {
        line([[15.5, -16.5], [21, -16.5]], "#ffffff", 1.7);
        line([[18.2, -16.5], [18.2, -7.8]], "#ffffff", 1.7);
        shape("M23.4,-16.5 L28,-16.5 L25.6,-13 C30,-13 29.4,-7.8 25.8,-7.8 Q23.8,-7.8 23,-9.4", null, "#ffffff", 1.7);
    }
}

// The cat gives a task, a small robot writes the code, and both are glad.
function agent(t, age, o) {
    const cycle = age % sceneDurations.agent;
    const typing = max(0, min(cycle, 8.5) - 2);
    const done = max(0, cycle - 8.5);
    const point = cycle < 2;
    terminal(age, { typing, done });
    at(-16.4, 0, 0, () => sit(t, {
        shut: done > 0 || o.shut,
        happy: done > 0,
        ear: o.ear,
        look: 1,
        glasses: true,
        headphones: o.headphones,
        sway: done ? sin(t * 7) * 0.8 : 0,
        mirrored: true,
        paw: point ? [10.5, -10 + sin(t * 9) * 1.5] : null
    }));
    at(3.6, 0, 0, () => robot(t, { typing: typing > 0 && !done, done: done > 0 }));
}

// Claude and Codex face inward, with their hands 18 units from the cat.
function teammates(t, hand) {
    for (const side of [-1, 1])
        at(side * 24.4, 0, 0, () => side < 0 ? clawd(t, hand(side)) : robot(t, { hand: hand(side) }), side > 0);
}

function ball(t, age, o) {
    const x = 17 * sin(age * PI / 2);
    const reach = abs(x) / 17;
    const kick = max(0, 1 - abs(abs(x) - 4) / 4);
    teammates(t, side => -7 + 4 * max(0, side * x / 17) ** 4);
    sit(t, { shut: o.shut, ear: o.ear, headphones: o.headphones, look: x / 12, sway: x / 22, step: -Math.sign(x) * 2.8 * kick });
    // The ball hops once on either side of the cat's paws.
    at(x, -3.1 - 12 * reach * (1 - reach), x / 3, () => {
        el(0, 0, 3, 3, C.yarn);
        shape("M-2.6,-1 Q0,1 2.6,-1", null, C.muzzle, 1.1);
    });
}

function rope(t, age, o) {
    const phase = age * 2 * PI / 1.5;
    const hand = -9 - 2 * cos(phase);
    const middle = -14 - 13 * cos(phase);
    const jump = max(0, -cos(phase));
    const drawRope = () => shape(`M-18,${hand} Q0,${2 * middle - hand} 18,${hand}`, null, C.noteLeft, 1.3);
    teammates(t, () => hand);
    // The rope passes in front on the way down and behind on the way up.
    if (sin(phase) <= 0)
        drawRope();
    at(0, -4 * jump, 0, () => {
        g.scale(1, 0.86);
        sit(t, { headphones: o.headphones, happy: true, shut: jump > 0.5 || o.shut, ear: jump * 0.25 });
    });
    if (sin(phase) > 0)
        drawRope();
}

// T3boii: an egg-shaped doll with T3 on his forehead.
// gulp: 0 to 1 while he swallows, suck: 0 to 1 while his lips are pursed.
function t3boii(t, o) {
    const step = o.dance ? sin(t * 7) : 0;
    for (const side of [-1, 1]) {
        const lift = max(0, side * step) * 1.6;
        line([[side * 3.6, -6], [side * 3.6, -1 - lift]], C.dollShade, 2.4);
        el(side * 4.1, -0.9 - lift, 2, 1, C.doll);
        const hand = o.dance ? [side * 12.4, -17 + side * step * 2.5] : [side * 12, -5.6 + sin(t * 2) * 0.4];
        line([[side * 9.4, -11], hand], C.dollShade, 2);
        el(hand[0], hand[1], 1.3, 1.3, C.doll);
    }
    at(step * 0.6, -3.6, step * 0.05, () => {
        g.scale(1 + 0.07 * o.gulp, 1 - 0.05 * o.gulp);
        shape("M-10.6,-10 C-10.6,-16.6 -6.4,-21.4 0,-21.4 C6.4,-21.4 10.6,-16.6 10.6,-10 C10.6,-3.8 6.2,0 0,0 C-6.2,0 -10.6,-3.8 -10.6,-10 Z",
            C.doll, C.dollShade, 0.7);
        const logo = o.glow ? C.stripe : C.ink;
        line([[-3.7, -18.4], [-0.5, -18.4]], logo, 1.2);
        line([[-2.1, -18.4], [-2.1, -14.4]], logo, 1.2);
        shape("M0.9,-18.4 L3.6,-18.4 L2.2,-16.8 C4.2,-16.8 4,-14.4 2.2,-14.4 Q1.2,-14.4 0.7,-15.1", null, logo, 1.1);
        for (const x of [-4.4, 4.4]) {
            if (o.shut) {
                shape(`M${x - 1.8},-10.2 Q${x},-8.8 ${x + 1.8},-10.2`, null, C.dollShade, 1);
                continue;
            }
            el(x, -10.4, 2.3, 1.9, C.dollShade);
            el(x, -10.3, 1.9, 1.5, "#ffffff");
            if (o.glow)
                continue;
            // Heavy lids keep his sleepy stare.
            el(x + o.look[0], -9.9 + o.look[1], 1.1, 1.1, C.ink);
            shape(`M${x - 2.4},-10.5 C${x - 2.2},-13 ${x + 2.2},-13 ${x + 2.4},-10.5 Z`, C.doll);
            line([[x - 2.1, -10.5], [x + 2.1, -10.5]], C.dollShade, 0.8);
        }
        if (o.suck > 0.1) {
            el(0, -5, 1 + 0.7 * o.suck, 1 + 0.9 * o.suck, C.nose);
            el(0, -5, 0.5 + 0.7 * o.suck, 0.5 + 0.9 * o.suck, C.ink);
        } else if (o.dance) {
            shape("M-2.6,-5.8 Q0,-2.6 2.6,-5.8 Z", C.ink, C.nose, 1.1);
        } else {
            shape("M-2.8,-5 Q-1,-6.8 0,-6 Q1,-6.8 2.8,-5 Q0,-2.6 -2.8,-5 Z", C.nose);
            line([[-2.4, -5], [2.4, -5]], C.ink, 0.6);
        }
    });
}

// T3boii sends orbs out of his forehead, the cat bats them back and he swallows
// them. After the third one he powers up and both dance.
function orbs(t, age, o) {
    const cycle = age % sceneDurations.orbs;
    const throwing = cycle < 6.9;
    const phase = cycle % 2.3;
    const dollX = 16;
    const forehead = [dollX, -20], paw = [-4.5, -9], mouth = [dollX, -8.6];
    const out = max(0, min(1, phase / 0.9));
    const back = max(0, min(1, (phase - 1) / 0.6));
    const hit = throwing ? envelope(phase - 0.65, 0.7, 0.3) : 0;
    const [from, to, k] = phase < 1 ? [forehead, paw, out] : [paw, mouth, back];
    const x = from[0] + (to[0] - from[0]) * k;
    const y = from[1] + (to[1] - from[1]) * k - 4 * k * (1 - k) * (phase < 1 ? 3 : 7);
    const flying = throwing && back < 1;
    const beat = sin(t * 7);

    at(-15, 0, 0, () => sit(t, throwing
        ? { shut: o.shut, ear: o.ear, headphones: o.headphones, look: 1.2, mirrored: true, paw: hit > 0 ? [6 + 4 * hit, -2 - 6 * hit] : null }
        : { shut: true, happy: true, headphones: o.headphones, mirrored: true, sway: beat, step: beat * 2.4 }));
    at(dollX, 0, 0, () => t3boii(t, {
        shut: o.shut && throwing,
        look: flying ? [max(-0.8, min(0.8, (x - dollX) / 8)), y < -14 ? -0.4 : 0.2] : [0, 0],
        suck: throwing ? envelope(phase - 1.05, 0.65, 0.2) : 0,
        gulp: throwing ? envelope(phase - 1.6, 0.6, 0.25) : 0.5 + 0.5 * beat,
        dance: !throwing,
        glow: !throwing
    }));
    if (flying) {
        const size = 2.8 * min(1, out * 4, (1 - back) * 4);
        el(x, y, size, size, [C.robot, C.clawd, C.success][Math.floor(cycle / 2.3)]);
        el(x - size * 0.3, y - size * 0.35, size * 0.3, size * 0.25, "#ffffff");
    }
    if (!throwing) {
        for (let i = 0; i < 2; i++) {
            const rise = (cycle * 0.5 + i / 2) % 1;
            g.globalAlpha = sin(rise * PI);
            at(1 + sin(rise * 6 + i * 3) * 2, -8 - rise * 15, 0, () =>
                shape("M0,2.4 C-5,-1 -2,-3.6 0,-1.2 C2,-3.6 5,-1 0,2.4 Z", C.nose));
        }
        g.globalAlpha = 1;
    }
}

// Horizontal head position in each drawing, relative to the canvas center.
function headX(pose, left) {
    const side = left ? -1 : 1;
    switch (pose) {
    case "walk":
    case "run":
    case "stretch": return 10 * side;
    case "yarn": return -9 * side;
    case "focus": return -8;
    case "agent": return -16.4;
    case "orbs": return -15;
    case "sleep": return -5.5;
    default: return 0;
    }
}

// pose: walk, run, sit, music, focus, letter, sleep or a key of durations or sceneDurations.
// age: seconds since the pose started.
function paint(ctx, colors, t, pose, age, options) {
    g = ctx;
    C = colors;
    const shut = t % 3.9 > 3.7;
    const ear = t % 2.7 < 0.2 ? 0.22 : 0;
    const beat = sin(t * 7);

    if (pose === "walk") {
        at(0, 0, 0, () => walk(t, { shut, letter: options.letter }), options.left);
    } else if (pose === "run") {
        at(0, 0, 0, () => walk(t, { run: true }), options.left);
    } else if (pose === "wave") {
        at(0, 0, 0, () => wave(t, age), options.left);
    } else if (pose === "knead") {
        knead(t, age);
    } else if (pose === "laser") {
        at(0, 0, 0, () => laser(t, age), options.left);
    } else if (pose === "wash") {
        wash(t, age);
    } else if (pose === "stretch") {
        at(0, 0, 0, () => stretch(t, age), options.left);
    } else if (pose === "loaf") {
        loaf(t);
    } else if (pose === "yarn") {
        at(0, 0, 0, () => yarn(t, age), options.left);
    } else if (pose === "butterfly") {
        butterfly(t, age);
    } else if (pose === "ball") {
        ball(t, age, { shut, ear, headphones: options.headphones });
    } else if (pose === "rope") {
        rope(t, age, { shut, headphones: options.headphones });
    } else if (pose === "orbs") {
        orbs(t, age, { shut, ear, headphones: options.headphones });
    } else if (pose === "agent") {
        agent(t, age, { shut, ear, headphones: options.headphones });
    } else if (pose === "sleep") {
        sleep(t);
    } else if (pose === "music") {
        sit(t * 2, { shut: true, happy: true, headphones: true, sway: beat, step: beat * 2.4 });
        notes(t);
    } else if (pose === "focus") {
        at(-8, 0, 0, () => sit(t, { shut, ear, look: 0.9, typing: true, headphones: options.headphones }));
        desk(t);
    } else if (pose === "letter") {
        at(0, -abs(sin(t * 5)) * 0.8, 0, () => sit(t * 1.6, { shut: true, happy: true, letter: true }));
    } else {
        sit(t, { shut, ear, look: sin(t * 0.9) });
    }
}
