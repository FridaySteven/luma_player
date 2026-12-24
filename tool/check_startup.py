"""Measure real player starts and deep resumes on a dedicated Luma virtual device."""

import argparse
from hashlib import sha256
from pathlib import Path
import subprocess
import tempfile
import uuid

from check_formats import stage
from check_system_modes import virtual


def fixture(ffmpeg, folder):
    # 2:02:06 with 24 frames/second, 6-second GOPs and a video index
    # of 175824 samples. Remux a short moving test pattern to keep it small.
    snippet = folder / "moving.mp4"
    source = folder / "bench-startup.mp4"
    run = [ffmpeg, "-nostdin", "-loglevel", "error"]
    subprocess.run([*run, "-f", "lavfi", "-i", "testsrc=s=1280x720:r=24:d=6",
                    "-c:v", "libx264", "-threads", "2", "-preset", "veryfast",
                    "-crf", "32", "-g", "144", "-sc_threshold", "0",
                    "-pix_fmt", "yuv420p", str(snippet)], check=True, timeout=90)
    subprocess.run([*run, "-stream_loop", "1220", "-i", str(snippet),
                    "-f", "lavfi", "-i", "anullsrc=r=24000:cl=mono", "-t", "7326",
                    "-c:v", "copy", "-c:a", "aac", "-b:a", "24k",
                    "-movflags", "+faststart", str(source)], check=True, timeout=180)
    return source


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    try:
        platform = virtual(args.target)
    except (ValueError, subprocess.SubprocessError) as err:
        parser.error(str(err))
    lab = "luma-lab-" + uuid.uuid4().hex
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        movie = fixture(args.ffmpeg, folder)
        digest = sha256(movie.read_bytes()).hexdigest()
        print(f"Testing {movie.stat().st_size} bytes, sha256={digest}", flush=True)
        stage(args.target, platform, lab, folder, [{"file": movie.name, "sha256": digest}])
    if virtual(args.target) != platform:
        raise RuntimeError("Virtual device changed during test")
    subprocess.run([
        "fvm", "flutter", "test", "--no-uninstall", "--no-pub", "-r", "expanded",
        "--dart-define-from-file=config/app.json", f"--dart-define=LUMA_STARTUP={lab}",
        "-d", args.target, "integration_test/startup_test.dart",
    ], check=True)


if __name__ == "__main__":
    main()
