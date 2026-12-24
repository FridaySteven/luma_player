"""Exercise Android Open with on the seeded emulator with a normal debug build."""

import argparse
from pathlib import Path
import re
import subprocess
import time
import uuid

from check_movie import SAMPLE, TOOLS, active_stereo, verify_sample
from check_system_modes import BUNDLE, run, virtual


def main():
    options = argparse.ArgumentParser(description=__doc__)
    options.add_argument("target")
    options.add_argument("--restart", action="store_true",
                         help="Stop playback of a scoped MKV, then check cleanup on relaunch")
    options.add_argument("--file", type=Path, default=TOOLS / "movie-fixtures/tos-1720x720-cfg01.mkv")
    args = options.parse_args()
    if virtual(args.target) != "android":
        options.error("Specify a running Android emulator")
    verify_sample(args.file)
    adb = ["adb", "-s", args.target]

    def shell(*cmd):
        return run(*adb, "shell", *cmd)

    def until(check, message, seconds=15):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            result = check()
            if result:
                return result
            time.sleep(.5)
        raise RuntimeError(message)

    base = "content://media/external/video/media"

    def lookup(name):
        rows = shell("content", "query", "--uri", base, "--projection", "_id:_display_name")
        result = re.search(r"\b_id=(\d+), _display_name=" + re.escape(name) + r"$", rows, re.M)
        return result[1] if result else None

    def launch(uri, mime):
        response = shell("am", "start", "-W", "-a", "android.intent.action.VIEW",
                         "-t", mime, "-d", uri, "--grant-read-uri-permission", "-p", BUNDLE)
        if "Status: ok" not in response:
            raise RuntimeError(response)
        return shell("pidof", BUNDLE)

    def snapshot(label):
        path = results / (label + ".png")
        with path.open("xb") as out:
            subprocess.run([*adb, "exec-out", "screencap", "-p"], stdout=out, check=True, timeout=12)
        print(path, flush=True)

    def codecs():
        log = run(*adb, "logcat", "-d", "--pid=" + pid, "-s", "CCodec:D", "flutter:E",
                  "ExoPlayerImpl:I", "AndroidRuntime:E")
        if "FATAL EXCEPTION" in log or "Unhandled Exception" in log:
            raise RuntimeError("Unhandled error while opening a video")
        return re.findall(r"Created component \[[^]]+\.(\w+)\.decoder\]", log), log.count("Release ")

    def started(expected, previous=0):
        tags, _ = codecs()
        video = {"h264", "avc"} if expected == "avc" else {expected}
        if not video.intersection(tags[previous:]):
            return False
        if expected == "avc":
            return "aac" in tags[previous:]
        # The real-time source supplies PCM. Require an active stereo mixer
        # track in this process, not a codec name or a log from a prior run.
        audio = shell("dumpsys", "media.audio_flinger")
        return active_stereo(audio, pid) is not None

    def private_files(directory, pattern):
        listing = shell("run-as", BUNDLE, "ls", "-1", directory, "2>/dev/null", "||", "true")
        return {name for name in listing.splitlines() if re.fullmatch(pattern, name)}

    def inputs():
        return private_files("cache/luma-session", r"video-[0-9a-f-]+\.[A-Za-z0-9]{1,8}")

    def prepared(owner):
        return private_files("code_cache/feed-video-movies-v1", rf"feed-movie-{owner}-[A-Za-z0-9]{{6}}")

    normal = lookup("Island from Above.mp4")
    if not normal:
        options.error("Seed the virtual library first")
    test = "luma-open-" + uuid.uuid4().hex
    results = Path("build") / test
    results.mkdir()
    filename = test + ".mkv"
    remote = "/sdcard/Movies/LumaVirtual/" + filename
    if shell("if [ -e " + remote + " ]; then echo exists; fi"):
        raise RuntimeError("Staging path already exists")
    run(*adb, "push", str(args.file), remote)

    def scan():
        shell("am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE",
              "-d", "file://" + remote)

    try:
        scan()
        movie = until(lambda: lookup(filename), "Media scan failed")
        shell("am", "force-stop", BUNDLE)
        before = inputs()
        # The generic file collection forces a scoped copy even with gallery access.
        files = "content://media/external/file/"
        uri = base + "/" + movie
        pid = launch(files + movie if args.restart else uri, "video/x-matroska")
        until(lambda: started("hevc"), "Missing HEVC or stereo PCM output", 15)
        time.sleep(3)
        if prepared(pid):
            raise RuntimeError("Unexpected full movie workspace")
        snapshot("cold-movie")
        if args.restart:
            previous, source, copies = pid, inputs() - before, prepared(pid)
            if len(source) != 1 or copies:
                raise RuntimeError(f"Expected one scoped source and no prepared movie, got {source}, {copies}")
            original = "cache/luma-session/" + next(iter(source))
            if shell("run-as", BUNDLE, "sha256sum", original).split()[0] != SAMPLE:
                raise RuntimeError("Scoped copy differs from the movie")
            shell("am", "force-stop", BUNDLE)
            pid = launch(uri, "video/x-matroska")
            if pid == previous:
                raise RuntimeError("No process restart")
            until(lambda: started("hevc"), "Missing HEVC or stereo PCM after restart", 15)
            until(lambda: not prepared(previous) and not prepared(pid),
                  "Unexpected movie workspace on restart")
            until(lambda: source.isdisjoint(inputs()), "Restart retained the abandoned scoped input")
            print("Restart cleared the scoped input without creating a movie copy", flush=True)
            snapshot("reopened-movie")
        old, releases = codecs()
        # The shell can grant its MediaStore file URI. This collection does
        # not use Luma's direct video path, so it exercises the scoped copy.
        document = files + normal
        if launch(document, "video/mp4") != pid:
            raise RuntimeError("Warm open unexpectedly restarted the process")
        until(lambda: started("avc", len(old)), "Missing AVC or AAC after warm open")
        time.sleep(1)
        snapshot("warm-mp4")
        tags, switched = codecs()
        print("Movie decoders", old, "switch decoders", tags[len(old):], flush=True)
        if switched <= releases or "hevc" in tags[len(old):]:
            raise RuntimeError("Old decoder retained or restarted during switch")
        shell("input", "keyevent", "KEYCODE_BACK")
        until(lambda: codecs()[1] > switched, "Back did not release player")
        time.sleep(1)
        until(lambda: inputs() <= before, "Back retained a scoped input")
        snapshot("after-back")
        if BUNDLE not in shell("dumpsys", "activity", "top").split("ACTIVITY ")[-1].splitlines()[0]:
            raise RuntimeError("Back did not return to the library")
        print("Cold movie, warm document, player release and Back passed", flush=True)
    finally:
        # Only remove the byte-verified fixture created for this invocation.
        if shell("sha256sum", remote).split()[0] == SAMPLE:
            shell("rm", remote)
            scan()


if __name__ == "__main__":
    main()
