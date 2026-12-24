"""Verify full format runs before updating the app's offline comparison."""
import argparse
import csv
import json
from pathlib import Path

from check_formats import evaluate


def load_run(source, manifest):
    expected = {item["file"]: item for item in manifest}
    checked = {}
    with source.open(newline="") as data:
        for row in csv.DictReader(data):
            name = row["file"]
            if name not in expected or name in checked:
                raise ValueError(f"Unexpected or duplicate file {name}")
            item = expected[name]
            for key, value in item.items():
                if row[key] != ("" if value is None else str(value)):
                    raise ValueError(f"Fixture mismatch for {name} in {key}")
            for key in ("outputWidth", "outputHeight", "frames", "drops", "elapsedMs",
                        "durationMs", "stalls", "attempts", "slots"):
                row[key] = int(row[key])
                if row[key] < 0:
                    raise ValueError(f"Negative {key} for {name}")
            row["firstFrameMs"] = int(row["firstFrameMs"]) if row["firstFrameMs"] else None
            row["audioSelected"] = {"": None, "True": True, "False": False}[row["audioSelected"]]
            if row["outcome"] not in ("original", "remux", "encode", "rejected"):
                raise ValueError(f"Unknown playback route for {name}")
            rejected = row["outcome"] == "rejected"
            if rejected != bool(row["failure"]) or not 0 <= row["slots"] <= 2:
                raise ValueError(f"Unexpected failure or pool state for {name}")
            if not rejected and (row["frames"] < 3 or row["firstFrameMs"] is None
                                 or row["firstFrameMs"] < 0 or row["attempts"] < 1):
                raise ValueError(f"Incomplete playback evidence for {name}")
            row.update(item)
            assessment = evaluate(item, row)
            if (assessment["result"], assessment["missed"]) != (row["result"], row["missed"]):
                raise ValueError(f"Classification mismatch for {name}")
            checked[name] = assessment
    if checked.keys() != expected.keys():
        raise ValueError(f"Incomplete matrix in {source}")
    return [checked[item["file"]] for item in manifest]


def write_csv(destination, rows, *, movie=False):
    if movie:
        for row in rows:
            if row["slots"] > 1 or (row["outcome"] != "rejected" and row["slots"] != 1):
                raise ValueError(f"Unexpected movie player count for {row['file']}")
    with destination.open("w", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=list(rows[0].keys()), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--movie", action="store_true",
                        help="Verify single-player runs and write docs/movie-playback.csv only")
    parser.add_argument("--run", action="append", nargs=2, required=True, metavar=("LABEL", "CSV"))
    parser.add_argument("--manifest", type=Path,
                        default=Path("../flutter_native_video_player/build/fixtures/bench-matrix.json"))
    args = parser.parse_args()
    manifest = json.loads(args.manifest.read_text())
    if not manifest or len(set(item["file"] for item in manifest)) != len(manifest):
        parser.error("Use a complete manifest with distinct input names")
    if len(set(label for label, _ in args.run)) != len(args.run):
        parser.error("Use a distinct label for each run")
    rows = [{"device": label, **record}
            for label, file in args.run for record in load_run(Path(file), manifest)]
    if args.movie:
        write_csv(Path("docs/movie-playback.csv"), rows, movie=True)
        print(f"Verified {len(rows)} movie results from {len(args.run)} runs")
        return
    page = Path("docs/index.html")
    start = '<script type="application/json" id="results">'
    prefix, _, text = page.read_text().partition(start)
    _, _, suffix = text.partition("</script>")
    if not prefix or not suffix:
        parser.error("The comparison page is missing its results block")
    compact = [{k: v for k, v in row.items() if k != "sha256"} for row in rows]
    data = json.dumps(compact, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    write_csv(Path("docs/playback.csv"), rows)
    page.write_text(prefix + start + data + "</script>" + suffix)
    print(f"Verified {len(rows)} results from {len(args.run)} runs")


if __name__ == "__main__":
    main()
