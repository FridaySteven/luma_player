"""Seed only an explicitly identified Android emulator or iOS simulator."""
import argparse
import json
from pathlib import Path
import re
import subprocess
from urllib.parse import quote

parser=argparse.ArgumentParser()
parser.add_argument("target")
parser.add_argument("--videos",type=Path,default=Path("build/qa-media/videos"))
args=parser.parse_args()
files=sorted([f.resolve() for f in args.videos.iterdir() if f.is_file() and
              f.suffix.lower() in {".mp4",".mov",".m4v"} and not f.name.startswith("pending-")])
if not files:
    parser.error("Generate the test videos first.")

def invoke(*args):
    return subprocess.check_output(args, text=True, timeout=120).strip()

if re.fullmatch(r"emulator-\d+",args.target):
    adb=["adb","-s",args.target]
    if invoke(*adb,"shell","getprop","ro.kernel.qemu")!="1":
        parser.error("The target is not an Android emulator.")
    dest="/sdcard/Movies/LumaVirtual"
    invoke(*adb,"shell","mkdir","-p",dest)
    for f in files:
        if not re.fullmatch(r"[\w .–()-]+",f.name):
            parser.error("Use the generated fixture filenames.")
        remote=dest+"/"+f.name
        if invoke(*adb,"shell",f"if [ -e '{remote}' ]; then echo exists; fi")!="exists":
            print(invoke(*adb,"push",str(f),remote))
        invoke(*adb,"shell","am","broadcast","-a","android.intent.action.MEDIA_SCANNER_SCAN_FILE",
               "-d","file://"+quote(remote))
elif re.fullmatch(r"[A-Fa-f0-9-]{36}",args.target):
    known=json.loads(invoke("xcrun","simctl","list","devices","booted","--json"))["devices"]
    if not any(args.target==item["udid"] for group in known.values() for item in group):
        parser.error("Use an explicitly booted simulator UDID.")
    print(invoke("xcrun","simctl","addmedia",args.target,*map(str,files)))
else:
    parser.error("Only an emulator serial or simulator UDID is accepted.")
