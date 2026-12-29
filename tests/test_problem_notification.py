import contextlib
import copy
import importlib.util
import io
import json
import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

SCRIPT = (
    Path(__file__).resolve().parents[1]
    / "nix/home/gws/services/problem-notification.py"
)
spec = importlib.util.spec_from_file_location("problem_notification", SCRIPT)
problems = importlib.util.module_from_spec(spec)
spec.loader.exec_module(problems)

DRIVES = "/org/freedesktop/UDisks2/drives/"
NVME = DRIVES + "Fast_SECRET1"
ATA = DRIVES + "Old_SECRET2"


def variants(values):
    return {name: {"type": "?", "data": value} for name, value in values.items()}


class ProblemNotificationTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.state = Path(temporary.name) / "dotfiles/problems.json"
        self.desktop = True
        self.stopping = ""
        self.sent = []
        self.log = io.StringIO()
        self.date = "2026-12-28"
        self.mounts = ""
        self.free = 50
        self.nvme = {
            "SmartTemperature": 313,
            "SmartUpdated": time.time(),
            "SmartCriticalWarning": [],
        }
        self.nvme_smart = {
            "avail_spare": 100,
            "spare_thresh": 10,
            "percent_used": 5,
            "unsafe_shutdowns": 84,
            "media_errors": 0,
            "wctemp": 355,
            "warning_temp_time": 7,
            "critical_temp_time": 0,
        }
        self.ata = {
            "SmartTemperature": 303.15,
            "SmartUpdated": time.time(),
            "SmartEnabled": True,
            "SmartFailing": False,
            "SmartNumAttributesFailing": 0,
            "SmartNumBadSectors": 0,
            "RotationRate": 0,
        }
        self.ata_smart = {"endurance-remaining": (100, 100), "offline-uncorrectable": (100, 0)}
        for patch in (
            mock.patch.dict(os.environ, {"XDG_STATE_HOME": temporary.name}),
            mock.patch.object(problems, "today", lambda: self.date),
            mock.patch.object(problems.subprocess, "run", self.run_command),
            mock.patch.object(problems.os, "statvfs", self.statvfs),
            contextlib.redirect_stdout(self.log),
            contextlib.redirect_stderr(self.log),
        ):
            patch.__enter__()
            self.addCleanup(patch.__exit__, None, None, None)
        os.environ.pop("MONITOR_INVOCATION_ID", None)
        self.udisks_error = ""

    def statvfs(self, path):
        return SimpleNamespace(f_blocks=1000, f_bfree=self.free, f_bavail=self.free, f_frsize=10**6)

    def run_command(self, command, **_):
        output, code = "", 0
        if command[0] == "gdbus":
            code = int(not self.desktop)
        elif command[0] == "journalctl":
            output = self.stopping
        elif command[0] == "systemctl" and "show" in command:
            output = "Something useful\n"
        elif command[0] == "systemd-run":
            self.sent.append(tuple(command[-3:]))
        elif command[0] == "busctl":
            if self.udisks_error:
                return subprocess.CompletedProcess(command, 1, "", self.udisks_error)
            output = json.dumps({"data": [self.udisks(command)]})
        return subprocess.CompletedProcess(command, code, output, "")

    def udisks(self, command):
        self.assertIn("--allow-interactive-authorization=no", command)
        method = command[command.index("call") + 4]
        if method == "GetManagedObjects":
            drive = "org.freedesktop.UDisks2.Drive"
            return {
                "/org/freedesktop/UDisks2/Manager": {},
                NVME: {
                    drive: variants({"Model": "Fast"}),
                    "org.freedesktop.UDisks2.NVMe.Controller": variants(self.nvme),
                },
                ATA: {
                    drive: variants({"Model": "Old"}),
                    f"{drive}.Ata": variants(self.ata),
                },
            }
        # Any other method could start a test or wake the disk.
        self.assertEqual(method, "SmartGetAttributes")
        if command[command.index("call") + 2] == NVME:
            return variants(self.nvme_smart)
        return [
            [1, name, 0, value, value, 50, raw, 1, {}]
            for name, (value, raw) in self.ata_smart.items()
        ]

    def check(self, *ignored):
        self.sent.clear()
        mountinfo = self.state.parent.parent / "mountinfo"
        mountinfo.write_text(self.mounts)
        problems.check(SimpleNamespace(ignore_disk=ignored, mountinfo=mountinfo))
        return copy.copy(self.sent)

    def fail(self, unit="test.service"):
        self.sent.clear()
        problems.failed(SimpleNamespace(unit=unit))
        return copy.copy(self.sent)

    # Services

    def test_failure_names_the_unit_once_a_day(self):
        expected = [("Сбой: test", "Something useful", "test.service")]
        self.assertEqual(self.fail(), expected)
        self.assertEqual(self.fail(), [])
        self.assertEqual(self.check(), [])
        self.assertEqual(len(self.fail("other.timer")), 1)
        self.date = "2026-12-29"
        self.assertEqual(self.check(), [])
        self.assertEqual(self.fail(), expected)

    def test_stopping_on_purpose_is_no_failure(self):
        self.stopping = "Stopping test...\n"
        with mock.patch.dict(os.environ, {"MONITOR_INVOCATION_ID": "abc"}):
            self.assertEqual(self.fail(), [])
            self.stopping = ""
            self.assertEqual(len(self.fail()), 1)

    def test_failure_without_a_desktop_is_shown_after_login(self):
        self.desktop = False
        self.assertEqual(self.fail(), [])
        self.date = "2026-12-29"
        self.assertEqual(self.check(), [])
        self.desktop = True
        self.assertEqual(self.check()[0][0], "Сбой: test")
        self.assertEqual(self.check(), [])

    def test_notification_nobody_saw_is_repeated(self):
        self.fail()
        error = subprocess.CalledProcessError(1, "notify-send")
        args = SimpleNamespace(key="unit:test.service", title="a", text="b", unit="c")
        with mock.patch.object(problems.subprocess, "run", side_effect=error):
            with self.assertRaises(subprocess.CalledProcessError):
                problems.show(args)
        self.assertEqual(len(self.check()), 1)

    def test_damaged_state_does_not_hide_a_failure(self):
        self.state.parent.mkdir()
        self.state.write_text("{")
        self.assertEqual(len(self.fail()), 1)

    # Free space

    def test_low_space_only_on_real_writable_filesystems(self):
        self.mounts = "\n".join(
            [
                "1 0 259:2 / / rw - ext4 /dev/nvme0n1p2 rw",
                "2 1 259:2 /nix/store /nix/store ro - ext4 /dev/nvme0n1p2 rw",
                "3 1 259:3 / /my\\040disk rw shared:1 - btrfs /dev/sdb1 rw",
                "4 1 0:50 / /overlay rw - overlay overlay rw",
                "5 1 0:51 / /nas rw - nfs4 nas:/files rw",
                "6 1 7:0 / /image rw - ext4 /dev/loop0 rw",
                "7 1 8:1 / /run/media/gws/usb rw - vfat /dev/sdc1 rw",
                "8 1 8:2 / /frozen ro - ext4 /dev/sdd1 ro",
            ]
        )
        self.assertEqual(problems.filesystems(self.mounts), ["/", "/my disk"])
        self.free = 100
        self.assertEqual(self.check(), [])
        self.free = 99
        titles = [title for title, _, _ in self.check()]
        self.assertEqual(titles, ["Мало места на /", "Мало места на /my disk"])
        self.assertEqual(self.check(), [])
        self.date = "2026-12-29"
        self.assertEqual(len(self.check()), 2)

    def test_freed_space_is_not_reported_later(self):
        self.mounts = "1 0 259:2 / / rw - ext4 /dev/sda1 rw"
        self.desktop, self.free = False, 5
        self.check()
        self.desktop, self.free = True, 50
        self.assertEqual(self.check(), [])

    # Disks

    def days(self, *ignored):
        """Check on the next day."""
        self.date = f"{self.date[:-2]}{int(self.date[-2:]) + 1}"
        return [(title, text) for title, text, _ in self.check(*ignored)]

    def test_healthy_disks_stay_quiet(self):
        self.assertEqual(self.check(), [])
        self.assertEqual(self.days(), [])
        self.assertEqual(self.log.getvalue().count("no new problems"), 4)

    def test_disks_are_checked_once_a_day(self):
        self.check()
        self.nvme_smart["media_errors"] = 1
        self.assertEqual(self.check(), [])
        self.assertEqual(len(self.days()), 1)

    def test_counters_report_growth_only(self):
        self.nvme_smart["media_errors"] = 3
        expected = "ошибок чтения и записи: 3 (+3)"
        self.assertEqual(self.days(), [("Проблема с диском Fast", expected)])
        self.assertEqual(self.days(), [])
        self.nvme_smart.update(media_errors=5, warning_temp_time=9)
        ((_, text),) = self.days()
        self.assertEqual(text, "ошибок чтения и записи: 5 (+2)\nминут перегрева: 9 (+2)")

    def test_unsafe_shutdowns_are_only_logged(self):
        self.check()
        self.nvme_smart["unsafe_shutdowns"] = 90
        self.assertEqual(self.days(), [])
        self.assertIn("6 more unsafe shutdowns", self.log.getvalue())

    def test_levels_report_each_step_once(self):
        for used, notified in ((79, 0), (80, 1), (85, 0), (90, 1), (99, 0), (100, 1), (120, 0)):
            self.nvme_smart["percent_used"] = used
            self.assertEqual(len(self.days()), notified, used)
        for spare, notified in ((50, 0), (49, 1), (11, 0), (10, 1), (5, 0)):
            self.nvme_smart["avail_spare"] = spare
            self.assertEqual(len(self.days()), notified, spare)

    def test_temperature_uses_the_limit_of_the_disk(self):
        self.nvme["SmartTemperature"] = 354
        self.assertEqual(self.days(), [])
        self.nvme["SmartTemperature"] = 355
        self.assertEqual(self.days()[0][1], "температура 82 °C")
        self.assertEqual(self.days(), [])
        self.nvme["SmartTemperature"] = 313
        self.assertEqual(self.days(), [])
        self.nvme["SmartTemperature"] = 356
        self.assertEqual(len(self.days()), 1)

    def test_critical_warning(self):
        self.nvme["SmartCriticalWarning"] = ["readonly", "new_warning"]
        text = "диск перешёл в режим только для чтения\nnew_warning"
        self.assertEqual(self.days(), [("Проблема с диском Fast", text)])
        self.assertEqual(self.days(), [])

    def test_known_broken_sata_disk(self):
        self.ata.update(SmartFailing=True, SmartNumBadSectors=8)
        self.assertEqual(self.days("Old"), [])
        text = "диск сообщает о скором отказе\nповреждённых секторов: 8 (+8)"
        self.assertEqual(self.days(), [("Проблема с диском Old", text)])
        self.assertEqual(self.days(), [])
        self.ata["SmartNumBadSectors"] = 9
        self.assertEqual(self.days()[0][1], "повреждённых секторов: 9 (+1)")

    def test_sata_wear_and_unknown_values(self):
        self.ata.update(SmartNumBadSectors=-1, SmartNumAttributesFailing=-1)
        self.assertEqual(self.days(), [])
        self.ata_smart["endurance-remaining"] = (15, 15)
        self.assertEqual(self.days()[0][1], "износ 85 %")

    def test_old_values_are_read_again_later(self):
        self.nvme_smart["media_errors"] = 1
        self.nvme["SmartUpdated"] = time.time() - 2 * problems.FRESH
        self.assertEqual(self.check(), [])
        self.nvme["SmartUpdated"] = time.time()
        self.assertEqual(len(self.check()), 1)

    def test_new_problem_joins_one_that_was_not_shown(self):
        self.desktop = False
        self.nvme_smart["media_errors"] = 1
        self.check()
        self.nvme_smart["percent_used"] = 80
        self.assertEqual(self.days(), [])
        self.desktop = True
        ((_, text),) = [(title, text) for title, text, _ in self.check()]
        self.assertEqual(text, "ошибок чтения и записи: 1 (+1)\nизнос 80 %")

    def test_missing_udisks_does_not_stop_the_space_check(self):
        self.udisks_error = "Call failed: The name is not provided by any .service files"
        self.mounts, self.free = "1 0 259:2 / / rw - ext4 /dev/sda1 rw", 5
        self.assertEqual(len(self.check()), 1)
        self.assertIn("UDisks2 is not installed", self.log.getvalue())

    def test_serial_numbers_stay_private(self):
        self.ata["SmartFailing"] = True
        self.check()
        self.udisks_error = f"Unknown object {ATA}"
        self.days()
        self.assertNotIn("SECRET", self.log.getvalue() + self.state.read_text())


if __name__ == "__main__":
    unittest.main()
