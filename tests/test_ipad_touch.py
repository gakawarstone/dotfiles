"""Replay Moonlight's finger events through the touch converter."""
from pathlib import Path
import importlib.util
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / 'nix/home/gws/services/ipad-touch.py'
SPEC = importlib.util.spec_from_file_location('ipad_touch', SCRIPT)
ipad_touch = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ipad_touch)
RIGHT = 0x111


class GestureTests(unittest.TestCase):
    def setUp(self):
        self.log = []
        self.gestures = ipad_touch.Gestures(
            lambda *event: self.log.append(event),
            lambda *event: self.log.append(('pointer', *event)))

    def test_tap(self):
        self.gestures.move((0.5, 0.5), 0)
        self.gestures.left(True, 0)
        self.assertEqual(self.log, [])
        self.gestures.left(False, 0.3)
        self.assertEqual(self.log, [('down', (0.5, 0.5)), ('up', (0.5, 0.5))])

    def test_second_tap_without_movement(self):
        self.test_tap()
        self.gestures.left(True, 0)
        self.gestures.left(False, 0.3)
        self.assertEqual(self.log[2:], self.log[:2])

    def test_drag_starts_where_the_finger_landed(self):
        self.gestures.move((0.5, 0.5), 0)
        self.gestures.left(True, 0)
        self.gestures.move((0.5, 0.505), 0.1)
        self.assertEqual(self.log, [])
        self.gestures.move((0.5, 0.4), 0.2)
        self.gestures.left(False, 0.3)
        self.assertEqual(self.log, [
            ('down', (0.5, 0.5)), ('move', (0.5, 0.4)), ('up', (0.5, 0.4))])

    def test_long_press_is_only_a_right_click(self):
        self.gestures.move((0.2, 0.3), 0)
        self.gestures.left(True, 0)
        self.gestures.left(False, 0.65)
        self.gestures.button(RIGHT, True)
        self.gestures.tick(2)
        # Moonlight releases both buttons when the finger leaves the screen.
        self.gestures.left(False, 2)
        self.gestures.button(RIGHT, False)
        self.assertEqual(self.log, [
            ('pointer', (0.2, 0.3), RIGHT, True), ('pointer', (0.2, 0.3), RIGHT, False)])

    def test_trackpad_moves_the_pointer(self):
        self.gestures.move((0.1, 0.1), 0)
        self.gestures.tick(0.02)
        self.assertEqual(self.log, [])
        self.gestures.tick(0.06)
        self.gestures.move((0.2, 0.1), 0.07)
        self.assertEqual(self.log, [
            ('pointer', (0.1, 0.1), None, None), ('pointer', (0.2, 0.1), None, None)])


class ScreenTests(unittest.TestCase):
    def test_scaled_screen_to_the_right(self):
        desktop = {'name': 'DP-1', 'x': 0, 'y': 0, 'width': 2560, 'height': 1440,
                   'scale': 1, 'transform': 0}
        ipad = {'name': 'IPAD', 'x': 2560, 'y': 0, 'width': 2360, 'height': 1640,
                'scale': 2, 'transform': 0}
        x, y, width, height = ipad_touch.screen_box([desktop, ipad])
        self.assertAlmostEqual(x, 2560 / 3740)
        self.assertEqual(y, 0)
        self.assertAlmostEqual(width, 1180 / 3740)
        self.assertAlmostEqual(height, 820 / 1440)
        self.assertIsNone(ipad_touch.screen_box([desktop]))


if __name__ == '__main__':
    unittest.main()
