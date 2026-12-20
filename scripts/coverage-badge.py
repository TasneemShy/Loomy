#!/usr/bin/env python3
"""Coverage of a test run, per folder, and the number the README badge shows.

Usage: scripts/coverage-badge.py build/Check.xcresult [coverage.json]
Run the tests with -enableCodeCoverage YES first. Prints a Markdown table. With a second
argument, also writes the badge as JSON for shields.io.

The badge leaves out the screens (Loomy/Views and the app's entry point): they are checked by
hand against docs/qa/test-plan.md, so counting them would hide how well the logic is tested.
The table shows everything, so the whole picture stays visible.
"""
import json
import subprocess
import sys
from collections import defaultdict

TESTED = ("Logic", "Models", "Persistence", "Theme")

bundle = sys.argv[1]
report = json.loads(subprocess.check_output(["xcrun", "xccov", "view", "--report", "--json", bundle]))
app = next(target for target in report["targets"] if target["name"] == "Loomy.app")

lines = defaultdict(lambda: [0, 0])
for file in app["files"]:
    folder = file["path"].rsplit("/Loomy/", 1)[1].split("/")[0]
    for name in (folder, "Everything") + (("Badge",) if folder in TESTED else ()):
        lines[name][0] += file["coveredLines"]
        lines[name][1] += file["executableLines"]

missing = [folder for folder in TESTED if folder not in lines]
if missing:
    sys.exit(f"No coverage for {', '.join(missing)}. Was a folder renamed? Update TESTED.")


def percent(name):
    """Rounded down, so it never claims more than the tests reach."""
    covered, total = lines[name]
    return 100 * covered // total if total else 0


print("| Code | Line coverage |\n|---|---|")
for name in sorted(set(lines) - {"Badge", "Everything"}):
    print(f"| {name} | {percent(name)}% |")
print(f"| **Badge** ({', '.join(TESTED)}) | **{percent('Badge')}%** |")
print(f"| Everything, with the screens | {percent('Everything')}% |")

if len(sys.argv) > 2:
    value = percent("Badge")
    color = "brightgreen" if value >= 90 else "green" if value >= 80 else "yellow" if value >= 60 else "red"
    badge = {"schemaVersion": 1, "label": "logic coverage", "message": f"{value}%", "color": color}
    with open(sys.argv[2], "w") as file:
        json.dump(badge, file)
