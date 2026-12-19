# Loomy

iOS app for private tutors: students, subjects, sessions, payments and earnings.
SwiftUI + SwiftData + Swift Charts, iOS 26.2+, all data on device (no server, no account).

- Specs: `docs/specs/requirements.md`, `docs/specs/design.md`, `docs/specs/tasks.md` (the roadmap; one task = one branch = one PR).
- Source palettes for themes: `docs/design/palettes.md`.

## Build and check

```bash
scripts/check.sh          # build, plus unit tests once the LoomyTests target exists
```

Run it before every PR and report the real result. It picks an available iPhone simulator itself.
CI (`.github/workflows/ci.yml`) runs the same script on every PR and push to `main`, on `macos-26` with Xcode 26.6 pinned
(local development uses Xcode 27, so code must also compile with the stable Xcode). On failure the run uploads `Check.xcresult`, plus `crash-reports` if the tests crashed.
Xcode uses file-system synchronized groups: adding or deleting a `.swift` file under `Loomy/` needs no `project.pbxproj` edit.

## Git and PRs

- Never commit on `main`. Branch per task from `origin/main`: `<type>/<short-name>` (`feat/payment-model`, `fix/theme-tokens`).
- One task per branch, small Conventional Commits (`commit-message` skill), PR body from `.github/pull_request_template.md`.
- Never push, open, merge or force-push without the owner's explicit yes. Before asking, show branch, remote and `git log --oneline origin/main..HEAD`.
- Never commit `profile-facts.md`, `xcuserdata/` or anything personal.

## Working model

Multi-step work runs through `.claude/agents/task-orchestrator.md`: the main session follows that file and delegates to the
implementer and reviewer agents with the Agent tool (subagents cannot start subagents). Small fixes can be done directly.

| Agent | Owns |
|---|---|
| `swiftui-implementer` | Views, navigation, theming, charts, Face ID UI |
| `data-implementer` | `Loomy/Models`, SwiftData schema and migrations, money and balance logic, unit tests |
| `code-reviewer` | Read-only correctness and spec review of a diff |
| `accessibility-reviewer` | Read-only contrast, Dynamic Type, VoiceOver, RTL review |
| `manual-qa` | Runs the app in the Simulator and checks the changed flows |

## Code rules

- **Colors**: views use only theme tokens from `@Environment(\.theme)` (see the theme-tokens skill). No `Color.red`, `.blue`, hex literals or `Color("...")` in views. Every theme pair must pass WCAG AA (4.5:1 text, 3:1 large text/icons) in light and dark.
- **Money**: new money fields are `Decimal`, formatted with `FormatStyle.Currency`, never `%.0f`. Balance = payments − agreed amounts; the logic lives in the model/service layer, never in a view.
- **Persistence**: no `try? modelContext.save()`. Surface save errors to the user. Any change to a `@Model` stored property goes through a `VersionedSchema` + `SchemaMigrationPlan` (`swiftdata-migration` skill), with a migration test.
- **Logic out of views**: pricing, balances and payment allocation are plain Swift types with unit tests.
- Comments: only where the code cannot say it. Existing comments are in Arabic; new code comments may be in English.

## Hooks (`.claude/settings.json`)

- `protect-main.sh` (PreToolUse, Bash): blocks commit/push/merge on `main`, force-push and `--no-verify`.
- `swift-guard.sh` (PostToolUse, Edit/Write): flags newly added hardcoded colors and `try?` saves in the file just edited.
