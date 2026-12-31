"""Exercise embedded tracks and resume across two app launches on one virtual device."""
import argparse
from hashlib import sha256
from pathlib import Path
import subprocess
import tempfile
import uuid

from check_formats import stage
from check_system_modes import virtual


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target")
    parser.add_argument("--long-video", action="store_true",
                        help="Exercise a two-hour timeline instead of embedded tracks")
    parser.add_argument("--unindexed", action="store_true",
                        help="Use a two-hour fragmented MP4 without a segment index or seek trailer")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    if args.unindexed:
        args.long_video = True
    try:
        platform = virtual(args.target)
    except (ValueError, subprocess.SubprocessError) as err:
        parser.error(str(err))
    movie = Path("../flutter_native_video_player/example/assets/controls.mp4")
    name = "bench-long.mp4" if args.long_video else "bench-tracks.mp4"
    lab = "luma-lab-" + uuid.uuid4().hex
    with tempfile.TemporaryDirectory() as temporary:
        folder = Path(temporary)
        staged = folder / name
        if args.long_video:
            # Both long fixtures contain the same pictures and sound.
            flags = ("+frag_keyframe+empty_moov+default_base_moof+skip_trailer"
                     if args.unindexed else "+faststart")
            subprocess.run([args.ffmpeg, "-nostdin", "-loglevel", "error",
                            "-f", "lavfi", "-i", "testsrc2=s=160x90:r=1/2:d=7326",
                            "-f", "lavfi", "-i", "anullsrc=r=24000:cl=mono",
                            "-t", "7326", "-vf", "fps=24", "-c:v", "libx264",
                            "-threads", "2", "-preset", "ultrafast", "-crf", "34",
                            "-g", "48", "-sc_threshold", "0", "-pix_fmt", "yuv420p",
                            "-c:a", "aac", "-b:a", "24k", "-movflags", flags,
                            str(staged)], check=True, timeout=180)
        else:
            staged.write_bytes(movie.read_bytes())
        digest = sha256(staged.read_bytes()).hexdigest()
        print(f"Staging {name} in {lab}", flush=True)
        stage(args.target, platform, lab, folder, [{"file": name, "sha256": digest}])
    for phase in ("save", "reopen"):
        if virtual(args.target) != platform:
            raise RuntimeError("Virtual device changed during test")
        subprocess.run([
            "fvm", "flutter", "test", "--no-uninstall", "--no-pub", "-r", "expanded",
            "--dart-define-from-file=config/app.json", f"--dart-define=LUMA_TRACKS={lab}",
            f"--dart-define=LUMA_PHASE={phase}",
            f"--dart-define=LUMA_LONG={str(args.long_video).lower()}", "-d", args.target,
            "integration_test/reopen_test.dart",
        ], check=True)
    if not args.long_video and sha256(movie.read_bytes()).hexdigest() != digest:
        raise RuntimeError("Source changed during test")


if __name__ == "__main__":
    main()
