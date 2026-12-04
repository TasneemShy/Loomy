---
name: pr-workflow
description: Loomy's branch, commit, check and pull-request steps. Use when starting a task, committing, preparing to push, or opening a PR.
---

# Loomy PR workflow

## Start
1. `git fetch origin`
2. One worktree per task, from `origin/main`: `git worktree add -b <type>/<name> .claude/worktrees/<name> origin/main` (or `git switch -c <type>/<name> origin/main` when the checkout is clean).
3. Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `ci`. The name matches the task in `docs/specs/tasks.md`.

## While working
- Small Conventional Commits (`commit-message` skill), each building on its own.
- Update `docs/specs/*` in the same PR when a requirement or design decision changes; tick the task box.

## Before asking to push
1. `scripts/check.sh`, and keep its real output.
2. For UI changes: run the `manual-qa` agent or check the Simulator yourself, light and dark.
3. Show the owner: branch, remote, `git log --oneline origin/main..HEAD`, one-line summary, how it was tested. Wait for a clear yes.

## Push and PR (only after the yes)
```bash
git push -u origin <branch>
gh pr create --base main --title "<type>(<scope>): <summary>" --body-file <filled .github/pull_request_template.md>
```
Never merge, force-push or push to `main`; the owner reviews and merges.
