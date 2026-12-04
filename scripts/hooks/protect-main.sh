#!/usr/bin/env bash
# PreToolUse (Bash): block git actions that bypass the PR workflow.
# Best-effort text matching; GitHub branch protection is the real server-side guard.
set -uo pipefail
cmd=$(python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null || true)
[ -z "$cmd" ] && exit 0

block() { echo "protect-main: $1. Work on a branch and open a PR; the owner merges." >&2; exit 2; }

branch=$(git -C "${CLAUDE_PROJECT_DIR:-.}" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
# Commands may cd into a worktree first; use that directory's branch when present.
if [[ "$cmd" =~ cd[[:space:]]+\"([^\"]+)\" ]] || [[ "$cmd" =~ cd[[:space:]]+([^[:space:]\;\&]+) ]]; then
  b=$(git -C "${BASH_REMATCH[1]}" rev-parse --abbrev-ref HEAD 2>/dev/null) && branch="$b"
fi

if echo "$cmd" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+(commit|merge|rebase|cherry-pick)([[:space:]]|$)'; then
  [[ "$branch" == "main" || "$branch" == "master" ]] && block "refusing to change history directly on '$branch'"
fi
echo "$cmd" | grep -Eq 'git[^;&|]*push[^;&|]*(--force|-f([[:space:]]|$)|--force-with-lease)' && block "force-push is not allowed"
echo "$cmd" | grep -Eq 'git[^;&|]*push[^;&|]*[[:space:]:](main|master)([[:space:]]|$)' && block "pushing to main/master is not allowed"
echo "$cmd" | grep -Eq 'git[^;&|]*--no-verify' && block "--no-verify is not allowed"
echo "$cmd" | grep -Eq 'gh[[:space:]]+pr[[:space:]]+merge' && block "merging PRs is the owner's job"
if echo "$cmd" | grep -Eq 'git[^;&|]*[[:space:]]push([[:space:]]|$)'; then
  [[ "$branch" == "main" || "$branch" == "master" ]] && block "refusing to push from '$branch'"
fi
exit 0
