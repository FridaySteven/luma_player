"""Stage the plugin's generated matrix in a new isolated test directory.

Only use the explicit virtual library prepared for Luma. No samples are
bundled into the app. The integration case removes only its own test files.
"""

import argparse
from collections import Counter
import csv
from hashlib import sha256
import json
import math
from pathlib import Path
import re
import shutil
import subprocess
import sys
import uuid

from check_system_modes import BUNDLE, run, virtual


def stage(target, platform, lab, root, manifest, resume=False):
    if platform == "android":
        command = ["adb", "-s", target]
        directory = f"app_flutter/{lab}"
        if not resume:
            # A freshly installed app has no documents folder until its first launch.
            # Only the parent may already exist. Always require a fresh lab directory.
            run(*command, "shell", "run-as", BUNDLE, "mkdir", "-p", "app_flutter")
            run(*command, "shell", "run-as", BUNDLE, "mkdir", directory)
        existing = set(run(*command, "shell", "run-as", BUNDLE, "ls", "-1", directory).splitlines())
        if existing - {item["file"] for item in manifest}:
            raise ValueError("Unexpected content in staging directory")
    else:
        container = Path(run("xcrun", "simctl", "get_app_container", target, BUNDLE, "data"))
        directory = container / "Documents" / lab
        directory.mkdir(exist_ok=False)
    for entry in manifest:
        name = entry["file"]
        if not re.fullmatch(r"bench-[a-zA-Z0-9._-]+", name):
            raise ValueError("Unexpected input name")
        source = root / name
        if source.is_symlink() or sha256(source.read_bytes()).hexdigest() != entry["sha256"]:
            raise ValueError(f"Unexpected test file contents for {name}")
        if platform == "android":
            dest = directory + "/" + name
            if name not in existing:
                # A non-PTY shell waits for the writer's exit status. With
                # exec-in, the shell can still be flushing when stat runs.
                with source.open("rb") as movie:
                    subprocess.run([*command, "shell", "-T", "run-as", BUNDLE, "dd",
                                    f"of={dest}", "bs=65536"], stdin=movie, check=True,
                                   capture_output=True, timeout=60)
            digest = run(*command, "shell", "run-as", BUNDLE, "sha256sum", dest).split()[0]
            if digest != entry["sha256"]:
                raise ValueError(f"Incomplete staging of {name}")
        else:
            shutil.copyfile(source, directory / name)


def evaluate(item, result):
    """Use the same cadence and geometry limits as the plugin matrix."""
    row = {**item, **result}
    encoded = row["outcome"] == "encode"
    # Movie fallback uses -fpsmax 30, preserving lower frame rates.
    fps = min(30, row["fps"]) if encoded else row["fps"]
    seconds = row["seconds"]
    w, h = row["outputWidth"], row["outputHeight"]
    dimensions = 0 < max(w, h) <= 854 if encoded else (w, h) == (row["width"], row["height"])
    aspect = h > 0 and abs(w / h / (row["width"] / row["height"]) - 1) < 0.02
    checks = {
        "dimensions": dimensions,
        "aspect": aspect,
        "audio": row["audioSelected"] == (row["audio"] is not None),
        "cadence": min(60, fps) * seconds * 0.9 <= row["frames"] <= math.ceil(fps * seconds) + int(encoded),
        "stalls": row["stalls"] == 0,
        "timing": abs(row["elapsedMs"] - seconds * 1000) <= seconds * 150 + 120,
        "retry": row["outcome"] != "original" or row["attempts"] == 1,
    }
    if row["outcome"] == "rejected":
        return {**row, "result": "rejected", "missed": ""}
    missed = " ".join(name for name, passed in checks.items() if not passed)
    return {**row, "result": "degraded" if missed else "smooth", "missed": missed}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    parser.add_argument("--fixtures", type=Path, default=Path("../flutter_native_video_player/build/fixtures"))
    parser.add_argument("--only", nargs="+", help="Exact manifest filenames to select")
    parser.add_argument("--disable-encode", action="store_true",
                        help="Verify playback without preparing lower-resolution video")
    parser.add_argument("--resume-staging", help="Interrupted Android test directory, before playback")
    args = parser.parse_args()
    try:
        platform = virtual(args.target)
    except (ValueError, subprocess.SubprocessError) as err:
        parser.error(str(err))
    manifest = json.loads((args.fixtures / "bench-matrix.json").read_text())
    if args.only:
        manifest = [item for item in manifest if item["file"] in args.only]
        if len(manifest) != len(set(args.only)):
            parser.error("Unknown test video")
    if not manifest:
        parser.error("Generate the matrix before testing")
    lab = args.resume_staging or "luma-lab-" + uuid.uuid4().hex
    if args.resume_staging and (platform != "android" or not re.fullmatch(r"luma-lab-[0-9a-f]{32}", lab)):
        parser.error("Pass a previous Android staging run name")
    print(f"Staging {len(manifest)} files in {lab}", flush=True)
    stage(args.target, platform, lab, args.fixtures, manifest, bool(args.resume_staging))
    tests = ["fvm", "flutter", "test", "--no-pub", "--no-uninstall",
             "--dart-define-from-file=config/app.json", f"--dart-define=LUMA_LAB={lab}",
             f"--dart-define=LUMA_LAB_SIZE={len(manifest)}",
             f"--dart-define=LUMA_LAB_DISABLE_ENCODE={str(args.disable_encode).lower()}",
             "-d", args.target, "-r", "expanded", "integration_test/formats_test.dart"]
    results = {}
    with subprocess.Popen(tests, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, bufsize=1) as process:
        for line in process.stdout:
            print(line, end="", flush=True)
            if line.startswith("LUMA_FORMAT "):
                row = json.loads(line.split(" ", 1)[1])
                results[row["file"]] = row
        code = process.wait()
    if code:
        return code
    if set(results) != {row["file"] for row in manifest}:
        raise RuntimeError("Not every input has a result")
    destination = Path("build") / f"{args.target}-{lab}.csv"
    with destination.open("x", newline="") as out:
        rows = [evaluate(item, results[item["file"]]) for item in manifest]
        writer = csv.DictWriter(out, fieldnames=list(dict.fromkeys(k for row in rows for k in row)))
        writer.writeheader()
        writer.writerows(rows)
    print(Counter((row["outcome"], row["result"]) for row in rows))
    print(destination)
    return 0


if __name__ == "__main__":
    sys.exit(main())
