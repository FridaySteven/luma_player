"""Exercise Matroska audio recovery beside the normal format controls."""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

from check_movie import FFMPEG, TOOLS
from check_system_modes import virtual
from report import load_run


def verify_sound(rows):
    sound_cases = [row for row in rows if row["audio"] in ("ac3", "eac3")]
    if len(sound_cases) != 3:
        raise RuntimeError("Missing movie audio cases")
    for row in sound_cases:
        if (row["outcome"] not in ("original", "remux") or row["result"] != "smooth"
                or not row["audioSelected"] or row["slots"] != 1):
            raise RuntimeError(f"Movie sound or full-resolution playback failed for {row['file']}")
    print("All three AC-3/E-AC-3 cases retained their pictures and played with audio", flush=True)


def verify_rates(rows, disabled):
    for rate in (15, 120):
        row = next(r for r in rows if r["file"] == f"bench-rate-{rate}.mkv")
        if disabled and row["outcome"] == "rejected":
            if row["failure"] != "unsupported":
                raise RuntimeError(f"Unexpected rejection for {row['file']}")
            continue
        if (row["result"] != "smooth" or row["slots"] != 1 or
                (disabled and row["outcome"] == "encode")):
            raise RuntimeError(f"Movie cadence or fallback policy failed for {row['file']}")
        if row["outcome"] == "encode" and abs(row["durationMs"] - 2400) > 40:
            raise RuntimeError(f"Movie duration changed for {row['file']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    parser.add_argument("--disable-encode", action="store_true")
    args = parser.parse_args()
    virtual(args.target)
    root = TOOLS / "fixtures"
    rows = json.loads((root / "bench-matrix.json").read_text())
    controls = [
        "avc-mkv.mkv", "hevc-mkv.mkv", "hevc-720.mp4", "ffv1.mkv",
        "avc-silent.mp4", "avc-720.mp4", "theora.ogv", "mpeg4.mp4", "main10-sdr.mp4",
    ]
    with TemporaryDirectory(prefix="luma-mkv-") as work:
        lab = Path(work)
        manifest = []
        for suffix in controls:
            name = "bench-" + suffix
            row = next(row for row in rows if row["file"] == name)
            source = root / name
            if source.is_symlink() or hashlib.sha256(source.read_bytes()).hexdigest() != row["sha256"]:
                raise ValueError(f"Unexpected synthetic fixture {name}")
            shutil.copyfile(source, lab / name)
            manifest.append(row)
        for codec, sound in [("avc", "ac3"), ("hevc", "ac3"), ("avc", "eac3")]:
            source = next(row for row in manifest if row["file"] == f"bench-{codec}-720.mp4")
            name = f"bench-{codec}-{sound}.mkv"
            output = lab / name
            subprocess.run([
                str(FFMPEG), "-nostdin", "-v", "error", "-i", str(lab / source["file"]),
                "-c:v", "copy", "-c:a", sound, "-fflags", "+bitexact", str(output),
            ], check=True, timeout=30)
            manifest.append(dict(source, file=name, audio=sound,
                                 sha256=hashlib.sha256(output.read_bytes()).hexdigest()))
        # Exercise the software path at both sides of the 30 fps ceiling.
        for rate in (15, 120):
            name = f"bench-rate-{rate}.mkv"
            output = lab / name
            subprocess.run([
                str(FFMPEG), "-nostdin", "-v", "error", "-f", "lavfi", "-i",
                f"testsrc2=size=320x180:rate={rate}:duration=2.4",
                "-c:v", "ffv1", "-threads:v", "1", "-fflags", "+bitexact", str(output),
            ], check=True, timeout=30)
            manifest.append(dict(file=name, codec="ffv1", width=320, height=180,
                                 fps=rate, seconds=2.4, pixel="yuv420p", audio=None,
                                 transfer=None, sha256=hashlib.sha256(output.read_bytes()).hexdigest()))
        (lab / "bench-matrix.json").write_text(json.dumps(manifest))
        test = [sys.executable, "-B", "tool/check_formats.py", args.target, "--fixtures", work]
        if args.disable_encode:
            test.append("--disable-encode")
        result = None
        with subprocess.Popen(test, stdout=subprocess.PIPE, text=True) as process:
            for line in process.stdout:
                print(line, end="", flush=True)
                if line.startswith(f"build/{args.target}-luma-lab-") and line.strip().endswith(".csv"):
                    result = Path(line.strip())
            code = process.wait()
        if code:
            return code
        if not result or result.parent != Path("build") or result.is_symlink():
            raise RuntimeError("Missing movie audio report")
        checked = load_run(result, manifest)
        verify_sound(checked)
        verify_rates(checked, args.disable_encode)
        return 0


if __name__ == "__main__":
    sys.exit(main())
