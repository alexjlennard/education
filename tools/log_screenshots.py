"""Prints named UI test screenshots into the build log as small JPEGs, so they
can be looked at where build artifacts can't be downloaded.

python3 tools/log_screenshots.py build/shots/phone
"""
import base64, json, pathlib, subprocess, sys

source = pathlib.Path(sys.argv[1])
for test in json.loads((source / "manifest.json").read_text()):
    for item in test["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if not name[:2].isdigit():
            continue
        small = source / "small.jpg"
        subprocess.run(["sips", "-Z", "900", "-s", "format", "jpeg", "-s", "formatOptions", "55",
                        source / item["exportedFileName"], "--out", small], check=True, stdout=subprocess.DEVNULL)
        data = base64.b64encode(small.read_bytes()).decode()
        for i in range(0, len(data), 8000):
            print("SHOT", name, data[i:i + 8000])
