#!/usr/bin/env bash
# Copies Loomy's crash reports into a folder, so CI can upload them after a failed run.
# Usage: scripts/collect-crashes.sh <output folder>
set -euo pipefail

OUT="${1:?usage: scripts/collect-crashes.sh <output folder>}"
WAIT="${CRASH_WAIT_SECONDS:-30}"
PLACES=("$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports)

reports() { find "${PLACES[@]}" -name 'Loomy*.ips' -type f 2>/dev/null || true; }

# macOS writes a report some time after the crash.
END=$((SECONDS + WAIT))
while [ -z "$(reports)" ] && [ "$SECONDS" -lt "$END" ]; do sleep 2; done

mkdir -p "$OUT"
reports | while IFS= read -r report; do cp "$report" "$OUT/"; done

COUNT=$(find "$OUT" -name '*.ips' | wc -l | tr -d ' ')
echo "==> $COUNT crash report(s) collected"
if [ "$COUNT" = 0 ]; then
  echo "None found. If the tests crashed, this is what macOS has:"
  ls -la "${PLACES[@]}" 2>&1 || true
  launchctl print "gui/$(id -u)/com.apple.ReportCrash" 2>&1 | head -20 || true
fi
