"""Run the original Tears of Steel HEVC regression on a virtual device."""

import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import time
from tempfile import TemporaryDirectory
import uuid

from check_system_modes import BUNDLE, run, virtual
from check_formats import stage


SAMPLE = "39dc4b2d93724977a9f3b98bf93b5acca34af88bd4d8ed3ecd2b05eed4a49bb9"
TOOLS = Path("../flutter_native_video_player/build")
FFMPEG = (os.environ.get("FFMPEG") or shutil.which("ffmpeg")
          or TOOLS / "fixture_tools/imageio_ffmpeg/binaries/ffmpeg-macos-aarch64-v7.1")


def active_stereo(mixer, pid):
    """Identify the current mixer row, excluding retained add/remove history."""
    if not pid.isdigit():
        return None
    pattern = re.compile(r"^\s*(?:[A-Za-z]+\s+)?\d+\s+yes\s+" + re.escape(pid) +
                         r"/\s*\d+\s+.*\b00000003\s+48000\b")
    return next((line.strip() for line in mixer.splitlines() if pattern.search(line)), None)


def verify_sample(path):
    if (path.is_symlink() or not path.is_file() or path.stat().st_size != 96222521
            or hashlib.sha256(path.read_bytes()).hexdigest() != SAMPLE):
        raise ValueError("Use the unmodified tos-1720x720-cfg01.mkv file")


def raw_picture(args, frames):
    return subprocess.check_output([
        str(FFMPEG), "-hide_banner", "-loglevel", "error", "-threads", "2",
        *args, "-frames:v", str(frames), "-pix_fmt", "rgb24",
        "-an", "-sn", "-f", "rawvideo", "pipe:1",
    ], timeout=45)


def color_error(sample, at, path):
    # Average over small tiles so resize kernels and a 1px crop difference
    # cannot dominate. Compare hue separately from luminance. A green/purple
    # decoder error can leave the original brightness almost unchanged.
    scale = "scale=86:36:flags=area"
    image = raw_picture(["-i", str(path), "-vf",
                         "crop=min(iw\\,ih*1720/720):min(ih\\,iw*720/1720)," + scale], 1)
    reference = raw_picture(["-ss", f"{max(at/1000 - .35, 0):.4f}",
                             "-i", str(sample), "-vf", scale], 18)
    size = 86 * 36 * 3
    if len(image) != size or len(reference) < size:
        raise RuntimeError("Image decode failed")
    def error(pixels):
        brightness = hue = 0
        for index in range(0, size, 3):
            dr, dg, db = (image[i] - pixels[i] for i in range(index, index+3))
            brightness += abs(.299 * dr + .587 * dg + .114 * db)
            hue += (abs(dr-dg) + abs(db-dg)) / 2
        return round(brightness * 3 / size, 2), round(hue * 3 / size, 2)
    light, chroma = min((error(reference[i:i+size]) for i in range(0, len(reference), size)),
                        key=sum)
    print(f"Color at {at} ms: luma error {light}, chroma error {chroma}", flush=True)
    return light <= 13 and chroma <= 10


def verify_streams(source, copy, full, *, realtime=False):
    """Check complete decoded pictures and audible audio with bounded A/V drift."""
    from array import array
    def correlation(first, second):
        x = sum(first) / len(first)
        y = sum(second) / len(second)
        product = sum((a-x)*(b-y) for a,b in zip(first, second))
        norm = (sum((a-x)**2 for a in first) * sum((b-y)**2 for b in second)) ** .5
        return product / norm if norm else 0

    def output(path, *args):
        return subprocess.check_output([
            str(FFMPEG), "-nostdin", "-v", "error", "-threads", "3",
            "-i", str(path),
            *args, "pipe:1",
        ], timeout=480)

    def pixels(path):
        return output(path, "-map", "0:v:0", "-pix_fmt", "yuv420p", "-fps_mode", "passthrough",
                      "-f", "hash", "-hash", "sha256").strip()

    def envelope(path):
        # Compare energy over consecutive 20 ms windows, allowing for AAC
        # encoder priming and AC-3 downmix gains. Silence cannot pass.
        pcm = array("h", output(path, "-map", "0:a:0", "-ac", "1", "-ar", "8000",
                                "-f", "s16le"))
        if sys.byteorder != "little":
            pcm.byteswap()
        levels = [sum(map(abs, pcm[i:i+160])) / 160 for i in range(0, len(pcm)-159, 160)]
        if len(levels) < 36600 or max(levels) < 300:
            raise RuntimeError("Silent or truncated movie audio")
        return levels

    original = envelope(source)
    converted = envelope(copy)
    if abs(len(original) - len(converted)) > 5:
        raise RuntimeError("Movie audio changed duration")
    for center in (1100, 7150, 12900, 18350, 31750):
        start = center - 300
        stop = center + 300
        score, offset = max((correlation(original[start:stop], converted[start+i:stop+i]), i)
                            for i in range(-8, 9))
        print(f"Sound at {center//50}s: correlation {score:.3f}, offset {offset*20}ms", flush=True)
        if score < .88 or abs(offset) > 3:
            raise RuntimeError("Audio does not match the source")
    if not full:
        return
    actual = pixels(copy)
    if actual != pixels(source) or (realtime and actual !=
            b"SHA256=ef1afd133210eb8e9abc185cf74dbe1120455ee07eb45d48feb75831ce1826f8"):
        raise RuntimeError("Decoded pictures do not match the original")
    print("Full decoded video matches:", actual.decode(), flush=True)


def fetch_output(target, platform, lab, destination, size):
    if size <= 0 or size > 512 * 1024 * 1024:
        raise ValueError("Invalid audit size")
    if platform == "android":
        with destination.open("xb") as sink:
            subprocess.run(["adb", "-s", target, "exec-out", "run-as", BUNDLE, "cat",
                            f"app_flutter/{lab}/verification.mp4"], stdout=sink, check=True, timeout=60)
        run("adb", "-s", target, "shell", "run-as", BUNDLE, "touch", f"app_flutter/{lab}/verification.ok")
    else:
        root = Path(run("xcrun", "simctl", "get_app_container", target, BUNDLE, "data"))
        folder = root / "Documents" / lab
        shutil.copyfile(folder / "verification.mp4", destination)
        (folder / "verification.ok").touch(exist_ok=False)
    if destination.stat().st_size != size:
        raise RuntimeError("Incomplete audit")

def main():
    options = argparse.ArgumentParser(description=__doc__)
    options.add_argument("target")
    options.add_argument("--file", type=Path, default=TOOLS / "movie-fixtures/tos-1720x720-cfg01.mkv")
    options.add_argument("--full", action="store_true")
    options.add_argument("--interrupt", action="store_true",
                         help="Background Luma during streaming and verify it restarts on resume")
    options.add_argument("--resume", help="Retry this test's existing staging directory")
    args = options.parse_args()
    target = args.target
    platform = virtual(target)
    verify_sample(args.file)
    if not shutil.which(str(FFMPEG)):
        options.error("Provide a local FFmpeg executable via the FFMPEG environment variable")
    lab = args.resume or "luma-lab-" + uuid.uuid4().hex
    if not re.fullmatch(r"luma-lab-[a-f0-9]{32}", lab):
        options.error("Invalid staging directory")
    results = Path("build") / f"{target}-{lab}{'-retry' + uuid.uuid4().hex[:6] if args.resume else ''}"
    results.mkdir()
    print(results, flush=True)
    with TemporaryDirectory() as work:
        name = "bench-movie.mkv"
        shutil.copyfile(args.file, Path(work) / name)
        if args.resume and platform == "ios":
            container = Path(run("xcrun", "simctl", "get_app_container", target, BUNDLE, "data"))
            existing = container / "Documents" / lab / name
            if existing.is_symlink() or hashlib.sha256(existing.read_bytes()).hexdigest() != SAMPLE:
                raise ValueError("Unexpected movie fixture")
        else:
            stage(target, platform, lab, Path(work), [{"file":name, "sha256":SAMPLE}], bool(args.resume))
    tests = ["fvm", "flutter", "test", "--no-pub", "--no-uninstall",
             "--dart-define-from-file=config/app.json", f"--dart-define=LUMA_MOVIE={lab}",
             f"--dart-define=LUMA_MOVIE_FULL={str(args.full).lower()}",
             f"--dart-define=LUMA_MOVIE_INTERRUPT={str(args.interrupt).lower()}",
             "-d", target, "-r", "expanded", "integration_test/movie_test.dart"]
    interrupt = args.interrupt
    if interrupt and platform == "ios":
        run("xcrun", "simctl", "launch", target, "com.apple.Preferences")
    captures = []
    temporary = TemporaryDirectory(prefix='luma-seek-')
    copy = Path(temporary.name) / "output"

    with subprocess.Popen(tests, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, bufsize=1) as process:
        for line in process.stdout:
            print(line, end="", flush=True)
            if "LUMA_MOVIE {" not in line:
                continue
            row = json.loads(line.split("LUMA_MOVIE ", 1)[1])
            if interrupt and row.get("interruptStream"):
                interrupt = False
                if platform == "android":
                    run("adb", "-s", target, "shell", "input", "keyevent", "KEYCODE_HOME")
                else:
                    run("xcrun", "simctl", "launch", target, "com.apple.Preferences")
                time.sleep(3)
                if platform == "android":
                    run("adb", "-s", target, "shell", "am", "start", "-n", BUNDLE + "/.MainActivity")
                else:
                    run("xcrun", "simctl", "launch", target, BUNDLE)
            if platform == "android" and row.get("elapsed") in (60, 360, 660, 720):
                pid = run("adb", "-s", target, "shell", "pidof", BUNDLE)
                mixer = run("adb", "-s", target, "shell", "dumpsys", "media.audio_flinger")
                print("Android stereo mixer:", active_stereo(mixer, pid), flush=True)
            if "auditBytes" in row:
                fetch_output(target, platform, lab, copy, row["auditBytes"])
            if "capture" in row:
                path = results / f"frame-{row['capture']}.png"
                if platform == "android":
                    with path.open("xb") as out:
                        subprocess.run(["adb", "-s", target, "exec-out", "screencap", "-p"],
                                       stdout=out, check=True, timeout=25)
                else:
                    subprocess.run(["xcrun", "simctl", "io", target, "screenshot", str(path)],
                                   check=True, timeout=25)
                captures.append((row["capture"], path))
                ack = f"capture-{int(row['capture'])}.ok"
                if platform == "android":
                    run("adb", "-s", target, "shell", "run-as", BUNDLE, "touch", f"app_flutter/{lab}/{ack}")
                else:
                    root = Path(run("xcrun", "simctl", "get_app_container", target, BUNDLE, "data"))
                    (root / "Documents" / lab / ack).touch(exist_ok=False)
        code = process.wait()
    colors = [color_error(args.file, at, path) for at, path in captures]
    try:
        if copy.is_file():
            verify_streams(args.file, copy, args.full, realtime=True)
        elif not code:
            raise RuntimeError("No stream audit to verify")
    finally:
        temporary.cleanup()
    if not all(colors):
        raise RuntimeError("Output differs from original picture")
    if code:
        return code
    if len(captures) != 9:
        raise RuntimeError("Missing seek captures")
    verify_sample(args.file)
    print("Source preserved, nine color checks and audio checks passed", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
