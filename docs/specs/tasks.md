# Loomy: Tasks

One task = one branch from `origin/main` = one PR. Tick a box in the PR that completes it.
Order matters where noted; otherwise tasks can run in parallel in separate worktrees.

- [x] **T0 `chore/repo-hygiene`**: `.gitignore`, stop tracking `xcuserdata/`, `colors.rtf` → `docs/design/palettes.md`, delete dead `AppTheme.swift`.
- [x] **T1 `chore/claude-workflow`**: `CLAUDE.md`, these specs, agents, skills, hooks, PR template, `scripts/check.sh`.
- [x] **T2 `test/logic-tests`**: add `LoomyTests` target + shared scheme; extract `PricingCalculator` (rate × hours, solo/group, online/offline, now duplicated in `AddSessionView` and `EditPaymentView`) and test it; test current balance logic. _R5.1_
- [x] **T2a `fix/subject-delete-crash`**: deleting a subject leaves its sessions pointing at the deleted object (no inverse relationship on `Subject`), and reading `session.subject?.name` then crashes (SwiftData assertion) in the Sessions list/detail and Student list/detail. Add `Subject.sessions` with `.nullify` + inverse, introduce `LoomySchemaV1`/`V2` and the migration plan (`swiftdata-migration` skill), repair existing dangling references, and drop the `withKnownIssue` in `BalanceTests`. _Before T6. R3.4_
- [x] **T3 `ci/xcode-tests`**: GitHub Actions running `scripts/check.sh` on PRs to `main`. _After T2. R5.2_
- [ ] **T4 `fix/theme-tokens`**: D1; ~6 curated themes with light + dark; contrast test; replace the 16 hardcoded colors; delete asset-catalog theme folders. _After T2. R1_
- [ ] **T5 `feat/dashboard-charts`**: land the in-progress Dashboard chart work (selected-month bubble, average line, subject distribution) on theme tokens. _After T4._
- [ ] **T6 `feat/payment-model`**: D2 models, `Decimal`, `PaymentAllocator`, V2→V3 migration with balance-invariant test. _After T2. R2.1–R2.3, R2.6, R2.7_
- [ ] **T7 `feat/payment-ui`**: record-payment sheet, manage payment methods, student payment history, session paid status, dashboard by method. _After T6 (and T4 for colors). R2.2, R2.4, R2.5, R3.1_
- [ ] **T8 `fix/app-lock`**: D4. _R4.1, R4.2_
- [ ] **T9 `fix/save-errors`**: D3, remove every `try?` save. _R3.4_
- [ ] **T10 `feat/export-backup`**: D5. _After T6. R3.2, R3.3_
- [ ] **T11 `chore/release-prep`**: accessibility pass, RTL check, privacy manifest, app icon, screenshots in README, TestFlight. _Last. R4.3, R5.3_
