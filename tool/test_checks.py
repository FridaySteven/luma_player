"""Host-only checks. No simulator, phone or adb process is contacted."""
import csv
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from xml.etree import ElementTree

from check_formats import evaluate, stage
from check_movie import active_stereo, color_error, verify_streams
from check_movie_audio import verify_rates, verify_sound
from check_system_modes import virtual
from report import load_run, write_csv


class GalleryPermissionTest(unittest.TestCase):
    def test_legacy_write_is_limited_to_android_10_and_earlier(self):
        main = Path(__file__).resolve().parents[1] / "android/app/src/main"
        attr = "{http://schemas.android.com/apk/res/android}"
        manifest = ElementTree.parse(main / "AndroidManifest.xml")
        write, = [p for p in manifest.findall("uses-permission")
                  if p.get(attr + "name") == "android.permission.WRITE_EXTERNAL_STORAGE"]
        self.assertEqual(write.get(attr + "maxSdkVersion"), "29")
        flag = manifest.find("application").get(attr + "requestLegacyExternalStorage")
        self.assertEqual(flag, "@bool/luma_legacy_storage")
        for folder, expected in (("values", "false"), ("values-v29", "true"), ("values-v30", "false")):
            values = ElementTree.parse(main / "res" / folder / "storage.xml")
            self.assertEqual(values.findtext("bool[@name='luma_legacy_storage']"), expected)


class MovieMixerTest(unittest.TestCase):
    def test_only_active_stereo_for_current_pid_counts(self):
        row = "101 yes 4868/ 10213 233 61 A 0x000 00000001 00000003 48000 3"
        self.assertEqual(active_stereo(row, "4868"), row)
        for text in ("AT::remove " + row, row.replace("yes", "no"),
                     row.replace("4868", "14868"), row.replace("48000", "44100"),
                     row.replace("00000003", "00000001")):
            self.assertIsNone(active_stereo(text, "4868"))


class VirtualTargetTest(unittest.TestCase):
    @patch("check_system_modes.run")
    def test_no_automatic_or_hardware_targets(self, run):
        for target in ["", "all", "android", "booted", "physical-123", "emulator-5580;"]:
            with self.assertRaises(ValueError):
                virtual(target)
        run.assert_not_called()

    @patch("check_system_modes.run")
    def test_android_requires_explicit_emulator_and_guest_flag(self, run):
        run.return_value = "0"
        with self.assertRaises(ValueError):
            virtual("emulator-5580")
        run.return_value = "1"
        self.assertEqual(virtual("emulator-5580"), "android")
        run.assert_called_with("adb", "-s", "emulator-5580", "shell", "getprop", "ro.kernel.qemu")

    @patch("check_system_modes.run")
    def test_only_a_booted_ios_uuid_is_allowed(self, run):
        device = "00000000-0000-0000-0000-000000000000"
        run.return_value = '{"devices":{"runtime.tvOS-18-0":[{"udid":"' + device + '"}]}}'
        with self.assertRaises(ValueError):
            virtual(device)
        run.return_value = run.return_value.replace("tvOS", "iOS")
        self.assertEqual(virtual(device), "ios")
        run.assert_called_with("xcrun", "simctl", "list", "devices", "booted", "--json")

    @patch("check_system_modes.run", side_effect=subprocess.TimeoutExpired("adb", 1))
    def test_unavailable_emulator_does_not_fall_back_to_a_different_device(self, run):
        with self.assertRaises(subprocess.TimeoutExpired):
            virtual("emulator-5580")
        run.assert_called_once()

    @patch("check_formats.run", return_value="")
    def test_fresh_install_creates_only_the_documents_parent_idempotently(self, run):
        name = "luma-lab-" + "a" * 32
        stage("emulator-5580", "android", name, Path("."), [])
        calls = [call.args[6:] for call in run.call_args_list]
        self.assertEqual(calls, [("mkdir", "-p", "app_flutter"), ("mkdir", "app_flutter/" + name),
                                 ("ls", "-1", "app_flutter/" + name)])
        run.reset_mock()
        stage("emulator-5580", "android", name, Path("."), [], resume=True)
        self.assertEqual([call.args[6:] for call in run.call_args_list], [calls[-1]])


class MeasurementTest(unittest.TestCase):
    video = dict(width=1280, height=720, fps=30, seconds=2.4, audio="aac")
    result = dict(outcome="original", outputWidth=1280, outputHeight=720, frames=72,
                  audioSelected=True, stalls=0, elapsedMs=2410, attempts=1)

    def measured(self, **changes):
        return evaluate(self.video, {**self.result, **changes})

    def test_rejection_never_counts_as_smooth(self):
        rejected = self.measured(outcome="rejected", frames=0, outputHeight=0, outputWidth=0)
        self.assertEqual(rejected["result"], "rejected")
        self.assertEqual(self.measured()["result"], "smooth")

    def test_cadence_and_audio_failures_remain_visible(self):
        cases = [({"frames": 64}, "cadence"), ({"frames": 73}, "cadence"),
                 ({"elapsedMs": 3200}, "timing"), ({"stalls": 1}, "stalls"),
                 ({"attempts": 2}, "retry"), ({"audioSelected": False}, "audio"),
                 ({"outputWidth": 1920}, "aspect"), ({"outputWidth": 640}, "dimensions")]
        for changes, reason in cases:
            row = self.measured(**changes)
            self.assertEqual(row["result"], "degraded")
            self.assertIn(reason, row["missed"])

    def test_copy_quality_and_frame_rate_are_checked_independently(self):
        self.assertEqual(self.measured(outcome="encode")["result"], "degraded")
        downscaled = self.measured(outcome="encode", outputWidth=854, outputHeight=480, attempts=2)
        self.assertEqual(downscaled["result"], "smooth")
        self.assertEqual(downscaled["outcome"], "encode")
        self.assertEqual(self.measured(outcome="remux", attempts=2)["result"], "smooth")
        self.assertEqual(self.measured(outcome="remux", outputWidth=640, outputHeight=360)["result"], "degraded")

    def test_movie_encode_caps_high_rates_without_duplicating_slow_sources(self):
        for fps, frames in [(15, 36), (60, 72)]:
            original = {**self.video, "fps": fps}
            encoded = dict(self.result, outcome="encode", outputWidth=854, outputHeight=480, frames=frames)
            self.assertEqual(evaluate(original, encoded)["result"], "smooth")
            self.assertIn("cadence", evaluate(original, dict(encoded, frames=frames-10))["missed"])

    def test_high_fps_requires_display_cadence_and_a_silent_clip_needs_no_audio(self):
        original = {**self.video, "fps": 120, "audio": None}
        result = {**self.result, "frames": 144, "audioSelected": False}
        self.assertEqual(evaluate(original, result)["result"], "smooth")
        self.assertEqual(evaluate(original, {**result, "frames": 120})["result"], "degraded")


class MovieMeasurementTest(unittest.TestCase):
    @patch("builtins.print")
    def test_audio_cases_need_full_quality_picture_and_selected_audio(self, _print):
        row = dict(file="test.mkv", audio="ac3", audioSelected=True, slots=1,
                   result="smooth", outcome="remux")
        verify_sound([row, row, dict(row, audio="eac3")])
        for change in [dict(result="rejected"), dict(outcome="encode"), dict(audioSelected=False),
                       dict(slots=2), dict(result="degraded")]:
            with self.assertRaises(RuntimeError):
                verify_sound([row, row, dict(row, **change)])


    @patch("builtins.print")
    def test_software_frames_keep_duration_and_obey_user_choice(self, _print):
        rows = [dict(file=f"bench-rate-{rate}.mkv", slots=1, result="smooth",
                     durationMs=2400, outcome="encode") for rate in (15, 120)]
        verify_rates(rows, False)
        with self.assertRaises(RuntimeError):
            verify_rates(rows, True)
        with self.assertRaises(RuntimeError):
            verify_rates([rows[0], dict(rows[1], durationMs=2467)], False)
        rejected = [dict(r, outcome="rejected", result="rejected", failure="unsupported")
                    for r in rows]
        verify_rates(rejected, True)
        with self.assertRaises(RuntimeError):
            verify_rates(rejected, False)

    @patch("builtins.print")
    @patch("check_movie.raw_picture")
    def test_green_cast_fails_even_when_brightness_matches(self, raw, _print):
        original = bytes([96, 96, 96]) * (86 * 36)
        green = bytes([0, 164, 0]) * (86 * 36)
        raw.side_effect = [original, original, green, original]
        self.assertTrue(color_error("source", 22000, "capture"))
        self.assertFalse(color_error("source", 22000, "capture"))

    @patch("check_movie.subprocess.check_output", return_value=bytes(320))
    def test_empty_soundtrack_is_not_an_audio_pass(self, _run):
        with self.assertRaisesRegex(RuntimeError, "Silent or truncated"):
            verify_streams("source", "copy", False)


class ReportTest(unittest.TestCase):
    item = dict(file="bench-one.mp4", sha256="a" * 64, **MeasurementTest.video)
    row = dict(**item, **MeasurementTest.result, slots=1, failure="", durationMs=2400,
               drops=0, firstFrameMs=92, result="smooth", missed="")

    def report(self, *rows):
        with TemporaryDirectory() as directory:
            path = Path(directory, "sample.csv")
            with path.open("w", newline="") as f:
                writer = csv.DictWriter(f, fieldnames=list(self.row))
                writer.writeheader()
                writer.writerows(rows)
            return load_run(path, [self.item])

    def test_report_preserves_evidence_and_separates_rejections(self):
        self.assertEqual(self.report(self.row), [self.row])
        rejected = dict(self.row, outcome="rejected", result="rejected", frames=0,
                        firstFrameMs=None, failure="unsupported", audioSelected=None,
                        outputWidth=0, outputHeight=0, elapsedMs=0, durationMs=0)
        self.assertEqual(self.report(rejected), [rejected])

    def test_movie_reports_require_one_player_and_preserve_the_last_valid_file(self):
        with TemporaryDirectory() as directory:
            path = Path(directory, "movies.csv")
            rejected = dict(self.row, outcome="rejected", slots=0)
            write_csv(path, [self.row, rejected], movie=True)
            with path.open() as f:
                self.assertEqual([r["slots"] for r in csv.DictReader(f)], ["1", "0"])
            before = path.read_bytes()
            for item in (dict(self.row, slots=0), dict(self.row, slots=2), dict(rejected, slots=2)):
                with self.assertRaisesRegex(ValueError, "player count"):
                    write_csv(path, [item], movie=True)
                self.assertEqual(path.read_bytes(), before)

    def test_report_requires_all_sources_once_with_original_facts(self):
        for rows in [[], [self.row, self.row], [dict(self.row, file="other.mov")],
                     [dict(self.row, sha256="f" * 64)], [dict(self.row, width=854)]]:
            with self.assertRaises(ValueError):
                self.report(*rows)

    def test_report_does_not_trust_saved_classifications_or_invalid_counters(self):
        for changes in [dict(frames=48), dict(outcome="unknown"), dict(slots=3),
                        dict(firstFrameMs=None), dict(firstFrameMs=-5), dict(drops=-1),
                        dict(outcome="rejected", result="rejected"), dict(elapsedMs=1000)]:
            with self.assertRaises(ValueError):
                self.report(dict(self.row, **changes))


if __name__ == "__main__":
    unittest.main()
