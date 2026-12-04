#!/usr/bin/env bash
# PostToolUse (Edit|Write): flag Loomy rule breaks in lines just added to a .swift file.
# Only newly added lines are checked, so existing debt does not fire on every edit.
set -uo pipefail
file=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null || true)
[[ "$file" == *.swift ]] || exit 0
[ -f "$file" ] || exit 0
dir=$(dirname "$file")
git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

if git -C "$dir" ls-files --error-unmatch "$file" >/dev/null 2>&1; then
  added=$(git -C "$dir" diff -U0 HEAD -- "$file" | grep -E '^\+[^+]' | cut -c2-)
else
  added=$(cat "$file")
fi
[ -z "$added" ] && exit 0
code=$(echo "$added" | grep -vE '^[[:space:]]*//')

problems=()
if [[ "$file" == */Loomy/Views/* ]]; then
  echo "$code" | grep -Eq '(Color\.(red|green|blue|orange|yellow|pink|purple|gray|grey|black|white|cyan|mint|teal|indigo|brown)|\.(foreground(Color|Style)|tint|fill|stroke)\(\.(red|green|blue|orange|yellow|pink|purple|gray|black|white|brown|indigo)\b|Color\(red:|Color\(hex|Color\(")' \
    && problems+=("hardcoded color in a view: use theme tokens (CLAUDE.md > Colors)")
fi
echo "$code" | grep -Eq 'try\?[[:space:]]*[A-Za-z_.]*save\(' \
  && problems+=("'try? ... save()' hides save failures: surface the error (CLAUDE.md > Persistence)")

[ ${#problems[@]} -eq 0 ] && exit 0
{ echo "swift-guard: $file"; printf '  - %s\n' "${problems[@]}"; } >&2
exit 2
