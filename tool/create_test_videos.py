"""Local test videos for virtual devices. No app dependency or network requests."""
import argparse
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("--ffmpeg", default="ffmpeg")
parser.add_argument("--output", type=Path, default=Path("build/qa-media/videos"))
parser.add_argument("--sources", type=Path, help="Optional directory of numbered local test movies")
args = parser.parse_args()
args.output.mkdir(exist_ok=True, parents=True)

# Name, optional source number, length, output, sound, format.
cases = [
    ("Island from Above.mp4", 6, 38, (1280, 720), True, "h264"),
    ("Canyon at Noon.mov", 7, 23, (1280, 720), True, "hevc"),
    ("Wildflower Walk.mp4", 11, 19, (1080, 1920), False, "h264"),
    ("High Tide.mp4", 2, 64, (640, 360), True, "h264"),
    ("The Mountain Lake.mp4", 10, 31, (1920, 1080), True, "h264"),
    ("Milo in the Garden.mov", 12, 4, (1920, 1080), True, "h264"),
    ("Behind the Scenes – Sketching the summer collection.mp4", 1, 7, (720, 1280), True, "h264"),
    ("Ocean Study 02.m4v", 4, 56, (1280, 720), True, "h264"),
    ("On the Rocks.mp4", 3, 46, (640, 360), False, "h264"),
    ("After the Storm.mp4", 5, 85, (640, 360), True, "h264"),
]
for name, source_id, duration, (w, h), audio, codec in cases:
    target = args.output / name
    if target.exists():
        continue
    source = args.sources / f"{source_id}.mp4" if args.sources else None
    if source and source.is_file():
        cmd = ["-stream_loop", "-1", "-i", str(source)]
    else:
        cmd = ["-f", "lavfi", "-i", f"testsrc2=size={w}x{h}:rate=24"]
    if audio:
        cmd += ["-f", "lavfi", "-i", f"sine=frequency={200+source_id*20}:sample_rate=44100",
                "-map", "0:v:0", "-map", "1:a:0", "-af", "volume=0.2", "-c:a", "aac"]
    else:
        cmd += ["-an"]
    cmd += ["-vf", f"fps=24,scale={w}:{h}:force_original_aspect_ratio=increase,crop={w}:{h},setsar=1",
            "-c:v", "libx264" if codec == "h264" else "libx265", "-preset", "veryfast",
            "-threads", "3", "-pix_fmt", "yuv420p", "-crf", "25", "-g", "48"]
    if codec == "hevc":
        cmd += ["-tag:v", "hvc1", "-x265-params", "pools=2:frame-threads=2:log-level=error"]
    temp = target.with_name("pending-" + target.name)
    print(name, flush=True)
    subprocess.run([args.ffmpeg, "-nostdin", "-loglevel", "error", "-y", *cmd,
                    "-map_metadata", "-1", "-movflags", "+faststart", "-t", str(duration),
                    "-f", "mp4", str(temp)], check=True)
    temp.rename(target)
