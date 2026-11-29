"""Read the paired Xbox pad through SDL without grabbing the device."""

import ctypes as c
import os
from pathlib import Path
import sys
import time


def controller_index(sdl, address):
    for index in range(sdl.SDL_NumJoysticks()):
        path = sdl.SDL_GameControllerPathForIndex(index)
        if not path:
            continue
        event = Path(os.fsdecode(path)).name
        try:
            unique_id = (Path("/sys/class/input") / event / "device/uniq").read_text()
        except OSError:
            continue
        if unique_id.strip().lower() == address.lower():
            return index
    return None


def send_actions(sdl, pad):
    buttons = {"a": 0, "b": 1, "x": 2, "up": 11, "down": 12, "left": 13, "right": 14}
    directions = ("up", "down", "left", "right")
    held = set()
    repeat_at = 0
    ready = False
    while sdl.SDL_GameControllerGetAttached(pad):
        sdl.SDL_GameControllerUpdate()
        pressed = {
            action for action, button in buttons.items()
            if sdl.SDL_GameControllerGetButton(pad, button)
        }
        left_x = sdl.SDL_GameControllerGetAxis(pad, 0)
        left_y = sdl.SDL_GameControllerGetAxis(pad, 1)
        if abs(left_y) > 16000:
            pressed.add("up" if left_y < 0 else "down")
        elif abs(left_x) > 16000:
            pressed.add("left" if left_x < 0 else "right")
        # Require a neutral pad once, so a held button cannot launch a game on open.
        ready = ready or not pressed
        if ready and "b" in pressed - held:
            print("close", flush=True)
        elif ready:
            if "a" in pressed - held:
                print("launch", flush=True)
            elif "x" in pressed - held:
                print("layout", flush=True)
            direction = next((key for key in directions if key in pressed), None)
            now = time.monotonic()
            if direction and (direction not in held or now >= repeat_at):
                print(direction, flush=True)
                repeat_at = now + (0.38 if direction not in held else 0.13)
        held = pressed
        time.sleep(0.016)


def main(address):
    # Use Linux input paths so SDL controllers can be matched to the BlueZ address.
    os.environ["SDL_JOYSTICK_HIDAPI"] = "0"
    os.environ["SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS"] = "1"
    # Quickshell stops this process with SIGTERM, and we do not poll SDL_QUIT.
    os.environ["SDL_NO_SIGNAL_HANDLERS"] = "1"
    sdl = c.CDLL("libSDL2-2.0.so.0")
    sdl.SDL_GetError.restype = c.c_char_p
    sdl.SDL_GameControllerPathForIndex.restype = c.c_char_p
    sdl.SDL_GameControllerOpen.restype = c.c_void_p
    sdl.SDL_GameControllerGetAttached.argtypes = [c.c_void_p]
    sdl.SDL_GameControllerGetButton.argtypes = [c.c_void_p, c.c_int]
    sdl.SDL_GameControllerGetButton.restype = c.c_uint8
    sdl.SDL_GameControllerGetAxis.argtypes = [c.c_void_p, c.c_int]
    sdl.SDL_GameControllerGetAxis.restype = c.c_int16
    sdl.SDL_GameControllerClose.argtypes = [c.c_void_p]
    # BlueZ can report a connection before the input node is ready. Restart SDL's
    # scan on a miss so a device skipped during startup can still be found.
    while True:
        if sdl.SDL_Init(0x2000) != 0:  # SDL_INIT_GAMECONTROLLER
            raise RuntimeError(os.fsdecode(sdl.SDL_GetError()))
        try:
            index = controller_index(sdl, address)
            if index is not None and (pad := sdl.SDL_GameControllerOpen(index)):
                try:
                    send_actions(sdl, pad)
                finally:
                    sdl.SDL_GameControllerClose(pad)
                return
        finally:
            sdl.SDL_Quit()
        time.sleep(0.25)


if __name__ == "__main__":
    main(sys.argv[1])
