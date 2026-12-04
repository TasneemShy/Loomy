#!/usr/bin/env bash
# Pre-PR gate: build Loomy, and run unit tests once a test target exists.
# Usage: scripts/check.sh            (picks the newest iPhone simulator that meets the deployment target)
#        SIM_ID=<udid> scripts/check.sh
#        RESULT_BUNDLE=build/Check.xcresult scripts/check.sh   (keep an .xcresult, e.g. for CI artifacts)
#        scripts/check.sh CODE_SIGNING_ALLOWED=NO              (extra arguments go to xcodebuild)
set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT=Loomy.xcodeproj
SCHEME=Loomy
MIN_OS=$(grep -m1 'IPHONEOS_DEPLOYMENT_TARGET' "$PROJECT/project.pbxproj" | sed -E 's/.*= ([0-9.]+);/\1/')

if [ -z "${SIM_ID:-}" ]; then
  SIM_ID=$(xcrun simctl list devices available -j | MIN_OS="$MIN_OS" python3 -c '
import json, os, sys
need = tuple(int(p) for p in os.environ["MIN_OS"].split("."))
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(int(p) for p in runtime.rsplit(".iOS-", 1)[1].split("-"))
    if version < need:
        continue
    for d in devices:
        if d["name"].startswith("iPhone") and (best is None or version > best[0]):
            best = (version, d["udid"])
print(best[1] if best else "")')
fi
if [ -z "$SIM_ID" ]; then
  echo "No available iPhone simulator with iOS >= $MIN_OS. Install that runtime in Xcode > Settings > Components." >&2
  exit 1
fi

DEST="platform=iOS Simulator,id=$SIM_ID"
DERIVED="${DERIVED_DATA:-build/DerivedData}"
EXTRA=("$@")
if [ -n "${RESULT_BUNDLE:-}" ]; then
  rm -rf "$RESULT_BUNDLE"
  EXTRA+=(-resultBundlePath "$RESULT_BUNDLE")
fi

if xcodebuild -list -project "$PROJECT" 2>/dev/null | grep -q 'LoomyTests'; then
  echo "==> build + test on $SIM_ID (iOS >= $MIN_OS)"
  xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination "$DEST" -derivedDataPath "$DERIVED" -quiet ${EXTRA[@]+"${EXTRA[@]}"}
else
  echo "==> build on $SIM_ID (iOS >= $MIN_OS); no LoomyTests target yet, so no tests run"
  xcodebuild build -project "$PROJECT" -scheme "$SCHEME" -destination "$DEST" -derivedDataPath "$DERIVED" -quiet ${EXTRA[@]+"${EXTRA[@]}"}
fi
echo "==> check passed"
