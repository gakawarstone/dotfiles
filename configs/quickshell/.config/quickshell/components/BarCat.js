.pragma library

// Units: the bar is 30 high, and y = 0 is the cat's feet.
let g, C;
const { sin, cos, PI, abs, max } = Math;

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
    shape("M-1.7,3.6 Q-0.8,4.7 0,3.5 Q0.8,4.7 1.7,3.6", null, C.ink, 0.75);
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
        null, C.stripe, 3), o.typing);
    shape("M-6.6,-1.2 C-8,-7 -5,-12 0,-12 C5,-12 8,-7 6.6,-1.2 C5,0.2 -5,0.2 -6.6,-1.2 Z", C.fur);
    el(0, -5.4, 3.4, 4.6, C.muzzle);
    const step = o.step || 0;
    el(-3.6, -1.3 - max(0, step), 2.3, 1.5, C.muzzle);
    if (!o.typing)
        el(3.6, -1.3 - max(0, -step), 2.3, 1.5, C.muzzle);
    at(o.sway || 0, -16.4 + abs(o.sway || 0), (o.sway || 0) * 0.12, () => head(o));
}

function walk(t, o) {
    const phase = t * 9;
    const bob = abs(sin(phase)) * 0.7;
    const curl = sin(t * 4);
    shape(`M-10,-9 C-14,-10 -15,-14 ${-14 + curl},-17.5 Q-13.5,-20 ${-11 + curl * 1.4},-20`, null, C.stripe, 2.9);
    for (const [x, offset, color] of [[-7, 0, C.stripe], [5, PI, C.stripe], [-4, PI, C.fur], [8, 0, C.fur]]) {
        const footX = x + sin(phase + offset) * 2.6;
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

// pose: walk, sit, music, focus, letter or sleep.
function paint(ctx, colors, t, pose, options) {
    g = ctx;
    C = colors;
    const shut = t % 3.9 > 3.7;
    const ear = t % 2.7 < 0.2 ? 0.22 : 0;
    const beat = sin(t * 7);

    if (pose === "walk") {
        at(0, 0, 0, () => walk(t, { shut, letter: options.letter }), options.left);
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
