"""Copies named UI test screenshots out of an exported result bundle as small JPEGs.

For refreshing the README pictures from the "screenshots" build artifact, on a Mac:
python3 tools/collect_screenshots.py <unzipped artifact> docs/screens
"""
import json, pathlib, subprocess, sys

source, target = map(pathlib.Path, sys.argv[1:])
for device in ("phone", "pad"):
    manifest = source / device / "manifest.json"
    if not manifest.exists():
        continue
    (target / device).mkdir(parents=True, exist_ok=True)
    for test in json.loads(manifest.read_text()):
        for item in test["attachments"]:
            name = item["suggestedHumanReadableName"].split("_")[0]
            if name[:2].isdigit():
                subprocess.run(["sips", "-Z", "1100", "-s", "format", "jpeg", source / device / item["exportedFileName"],
                                "--out", target / device / f"{name}.jpg"], check=True, stdout=subprocess.DEVNULL)
