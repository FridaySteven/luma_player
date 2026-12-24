"""Drive PiP, background audio and sleep on one already seeded virtual device."""

import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import uuid


BUNDLE = "dev.nativevideo.luma"


def run(*cmd):
    return subprocess.check_output(cmd, timeout=30, text=True).strip()


def virtual(target):
    if re.fullmatch(r"emulator-\d+", target):
        if run("adb", "-s", target, "shell", "getprop", "ro.kernel.qemu") == "1":
            return "android"
    else:
        try:
            uuid.UUID(target)
        except ValueError:
            raise ValueError("Expected an emulator serial or simulator UDID.") from None
        runtimes = json.loads(run("xcrun", "simctl", "list", "devices", "booted", "--json"))["devices"]
        for runtime, devices in runtimes.items():
            if ".iOS-" in runtime and any(d["udid"] == target for d in devices):
                return "ios"
    raise ValueError("Target must be a booted Android emulator or iOS simulator.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    parser.add_argument("--verify-notification-icon", action="store_true",
                        help="Check the running Android service icon against the APK resource table")
    args = parser.parse_args()
    target = args.target
    try:
        platform = virtual(target)
    except (ValueError, subprocess.SubprocessError) as err:
        parser.error(str(err))
    android = platform == "android"
    if args.verify_notification_icon and not android:
        parser.error("The notification resource check requires an Android emulator")
    posted_icon = None
    adb = ["adb", "-s", target]
    sim = ["xcrun", "simctl"]
    if not android:
        # The first launch of Settings after a cold boot may take almost the
        # whole test interval. Make the later away transition a warm one.
        run(*sim, "launch", target, "com.apple.Preferences")
    tests = ["fvm", "flutter", "test", "--no-pub", "--no-uninstall",
             "--dart-define-from-file=config/app.json", "--dart-define=LUMA_VIRTUAL_OS=true",
             "-d", target, "-r", "expanded", "integration_test/system_modes_test.dart"]
    received = set()
    with subprocess.Popen(tests, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, bufsize=1) as process:
        for line in process.stdout:
            print(line, end="", flush=True)
            event = re.search(r"LUMA_OS_(PIP_STARTED|HOME_AUDIO|HOME_TIMER)\b", line)
            if not event or event[1] in received:
                continue
            received.add(event[1])
            if event[1] == "PIP_STARTED":
                for frame, delay in enumerate((1.8, 1.35)):
                    time.sleep(delay)
                    path = Path("build") / f"{target}-pip-{frame}.png"
                    if android:
                        with path.open("wb") as dst:
                            subprocess.run([*adb, "exec-out", "screencap", "-p"], stdout=dst,
                                           timeout=8, check=True)
                    else:
                        run(*sim, "io", target, "screenshot", str(path))
            else:
                if android:
                    run(*adb, "shell", "input", "keyevent", "KEYCODE_HOME")
                else:
                    run(*sim, "launch", target, "com.apple.Preferences")
                if args.verify_notification_icon and event[1] == "HOME_AUDIO":
                    time.sleep(0.7)
                    info = run(*adb, "shell", "dumpsys", "notification", "--package", BUNDLE)
                    pattern = r"icon=Icon\(typ=RESOURCE pkg=" + re.escape(BUNDLE) + r" id=(0x[0-9A-Fa-f]+)"
                    match = re.search(pattern, info)
                    posted_icon = match[1] if match else None
                    time.sleep(4.8)
                else:
                    time.sleep(5.5)
                if android:
                    run(*adb, "shell", "am", "start", "-n", BUNDLE + "/.MainActivity")
                else:
                    run(*sim, "launch", target, BUNDLE)
        code = process.wait()
    if code:
        return code
    if args.verify_notification_icon:
        symbols = Path("build/app/intermediates/runtime_symbol_list/debug/processDebugResources/R.txt")
        expected = re.search(r"^int drawable ic_luma_media (0x[0-9a-fA-F]+)", symbols.read_text(), re.MULTILINE)
        if not expected or not posted_icon or int(posted_icon, 16) != int(expected[1], 16):
            raise RuntimeError(f"Unexpected small icon {posted_icon} in audio notification")
        print(f"LUMA TEST — Notification icon matches ic_luma_media {posted_icon}")
    if not {"HOME_AUDIO", "HOME_TIMER"} <= received:
        raise RuntimeError("The test did not exercise both OS transitions.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
