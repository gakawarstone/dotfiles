"""Turn Moonlight's finger input into real touches on the iPad screen.

Moonlight's Touchscreen mode sends a finger as an absolute mouse: a drag holds
the left button, a long press releases it and presses the right one. This takes
over Sunshine's absolute mouse and sends drags and taps as touches, so that
applications scroll. Everything else still goes out as a mouse.
"""
import json
import os
import select
import socket
import time
from pathlib import Path

SOURCE = "libvirtualhid Mouse (Absolute)"
TOUCH_NAME = "ipad-touch"
OUTPUT = "IPAD"
# Same as Moonlight, which cancels its long press after this movement. Waiting
# for it keeps a long press from reaching the application as a touch as well.
DRAG_START = 0.01
# Moonlight replaces the left button with the right one after 0.65 seconds. Leave
# room for network delays, so that a long press is not also a tap.
LONG_PRESS = 0.55
# A finger moves the pointer and presses at once. Movement without a press for
# this long comes from a trackpad.
HOVER_DELAY = 0.05
TOUCH_MAX = 65535


class Gestures:
    """Takes positions as fractions of the iPad screen."""

    def __init__(self, touch, pointer):
        self.touch = touch  # touch("down" | "move" | "up", position)
        self.pointer = pointer  # pointer(position, button, pressed)
        self.position = (0.0, 0.0)
        self.origin = None  # Set while the left button is down.
        self.pressed_at = 0.0
        self.dragging = False
        self.hovering = False
        self.hover_since = None

    def move(self, position, now):
        self.position = position
        if self.origin is None:
            if self.hovering:
                self.pointer(position, None, None)
            elif self.hover_since is None:
                self.hover_since = now
            else:
                self.tick(now)
            return
        if not self.dragging:
            dx, dy = (a - b for a, b in zip(position, self.origin))
            if (dx * dx + dy * dy) ** 0.5 <= DRAG_START:
                return
            self.dragging = True
            self.touch("down", self.origin)
        self.touch("move", position)

    def tick(self, now):
        if self.hover_since is not None and now - self.hover_since >= HOVER_DELAY:
            self.hover_since = None
            self.hovering = True
            self.pointer(self.position, None, None)

    def left(self, pressed, now):
        self.hover_since = None
        self.hovering = False
        if pressed:
            self.origin = self.position
            self.pressed_at = now
            self.dragging = False
        else:
            self.finish(tap=now - self.pressed_at < LONG_PRESS)

    def finish(self, tap):
        if self.origin is None:
            return
        if self.dragging:
            self.touch("up", self.position)
        elif tap:
            self.touch("down", self.origin)
            self.touch("up", self.origin)
        self.origin = None
        self.dragging = False

    def button(self, code, pressed):
        self.hover_since = None
        self.pointer(self.position, code, pressed)


def screen_box(monitors):
    """Returns the iPad's position and size as fractions of the whole desktop."""
    boxes = {}
    for monitor in monitors:
        width, height = monitor["width"], monitor["height"]
        if monitor["transform"] % 2:
            width, height = height, width
        boxes[monitor["name"]] = (
            monitor["x"], monitor["y"], width / monitor["scale"], height / monitor["scale"])
    if OUTPUT not in boxes:
        return None
    left = min(box[0] for box in boxes.values())
    top = min(box[1] for box in boxes.values())
    width = max(box[0] + box[2] for box in boxes.values()) - left
    height = max(box[1] + box[3] for box in boxes.values()) - top
    x, y, w, h = boxes[OUTPUT]
    return (x - left) / width, (y - top) / height, w / width, h / height


def query_box():
    path = "{}/hypr/{}/.socket.sock".format(
        os.environ["XDG_RUNTIME_DIR"], os.environ["HYPRLAND_INSTANCE_SIGNATURE"])
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(1)
        connection.connect(path)
        connection.sendall(b"j/monitors")
        reply = b""
        while chunk := connection.recv(65536):
            reply += chunk
    return screen_box(json.loads(reply))


def find_source(evdev):
    for name in Path("/sys/class/input").glob("event*/device/name"):
        try:
            if name.read_text().strip() == SOURCE:
                return evdev.InputDevice(f"/dev/input/{name.parts[-3]}")
        except OSError as error:
            print("Cannot open the mouse:", error, flush=True)
    return None


def run(evdev, source):
    from evdev import AbsInfo, UInput, ecodes as e

    axes = {code: info for code, info in source.capabilities()[e.EV_ABS]}
    position_info = AbsInfo(0, 0, TOUCH_MAX, 0, 0, 0)
    touch_device = UInput({
        e.EV_KEY: [e.BTN_TOUCH],
        e.EV_ABS: [
            (e.ABS_X, position_info), (e.ABS_Y, position_info),
            (e.ABS_MT_SLOT, AbsInfo(0, 0, 1, 0, 0, 0)),
            (e.ABS_MT_TRACKING_ID, AbsInfo(0, 0, TOUCH_MAX, 0, 0, 0)),
            (e.ABS_MT_POSITION_X, position_info), (e.ABS_MT_POSITION_Y, position_info),
        ],
    }, name=TOUCH_NAME, input_props=[e.INPUT_PROP_DIRECT])
    pointer_device = UInput.from_device(source, name="ipad-touch-pointer")
    tracking_id = 0
    box = query_box()

    def touch(action, position):
        nonlocal tracking_id
        if action == "down":
            tracking_id = (tracking_id + 1) % TOUCH_MAX
            touch_device.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, tracking_id)
            touch_device.write(e.EV_KEY, e.BTN_TOUCH, 1)
        if action == "up":
            touch_device.write(e.EV_ABS, e.ABS_MT_TRACKING_ID, -1)
            touch_device.write(e.EV_KEY, e.BTN_TOUCH, 0)
        else:
            for value, single, multi in zip(
                    position, (e.ABS_X, e.ABS_Y), (e.ABS_MT_POSITION_X, e.ABS_MT_POSITION_Y)):
                value = round(min(max(value, 0), 1) * TOUCH_MAX)
                touch_device.write(e.EV_ABS, multi, value)
                touch_device.write(e.EV_ABS, single, value)
        touch_device.syn()

    def pointer(position, button, pressed):
        for axis, value, start, size in zip((e.ABS_X, e.ABS_Y), position, box[:2], box[2:]):
            info = axes[axis]
            value = info.min + (start + value * size) * (info.max - info.min)
            pointer_device.write(e.EV_ABS, axis, round(value))
        pointer_device.syn()
        if button is not None:
            pointer_device.write(e.EV_KEY, button, int(pressed))
            pointer_device.syn()

    gestures = Gestures(touch, pointer)
    raw = {axis: source.absinfo(axis).value for axis in (e.ABS_X, e.ABS_Y)}
    grabbed = False
    print("Converting", source.path, flush=True)
    try:
        while True:
            # Hyprland would otherwise keep a button pressed during the grab.
            if not grabbed and not source.active_keys():
                source.grab()
                grabbed = True
            ready, _, _ = select.select([source], [], [], HOVER_DELAY if gestures.hover_since else 1)
            now = time.monotonic()
            if not ready:
                gestures.tick(now)
                continue
            moved = False
            for event in source.read():
                if not grabbed:
                    continue
                if event.type == e.EV_ABS and event.code in raw:
                    raw[event.code] = event.value
                    moved = True
                elif event.type == e.EV_KEY:
                    if event.code == e.BTN_LEFT and event.value and gestures.origin is None:
                        box = query_box() or box
                    if moved:
                        gestures.move(to_screen(raw, axes, box, (e.ABS_X, e.ABS_Y)), now)
                        moved = False
                    if event.code == e.BTN_LEFT:
                        gestures.left(bool(event.value), now)
                    else:
                        gestures.button(event.code, bool(event.value))
                elif event.type == e.EV_SYN and moved:
                    gestures.move(to_screen(raw, axes, box, (e.ABS_X, e.ABS_Y)), now)
                    moved = False
    finally:
        gestures.finish(tap=False)
        touch_device.close()
        pointer_device.close()
        source.close()


def to_screen(raw, axes, box, codes):
    return tuple(
        ((raw[code] - axes[code].min) / (axes[code].max - axes[code].min) - start) / size
        for code, start, size in zip(codes, box[:2], box[2:]))


def main():
    import evdev

    # Sunshine creates the mouse when a stream starts and removes it afterwards.
    while True:
        source = find_source(evdev)
        if source and query_box():
            try:
                run(evdev, source)
            except OSError as error:
                print("Input device closed:", error, flush=True)
        elif source:
            source.close()
        time.sleep(1)


if __name__ == "__main__":
    main()
