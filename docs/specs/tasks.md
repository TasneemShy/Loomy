# Loomy: Tasks

One task = one branch from `origin/main` = one PR. Tick a box in the PR that completes it.
Order matters where noted; otherwise tasks can run in parallel in separate worktrees.

- [x] **T0 `chore/repo-hygiene`**: `.gitignore`, stop tracking `xcuserdata/`, `colors.rtf` → `docs/design/palettes.md`, delete dead `AppTheme.swift`.
- [x] **T1 `chore/claude-workflow`**: `CLAUDE.md`, these specs, agents, skills, hooks, PR template, `scripts/check.sh`.
- [x] **T2 `test/logic-tests`**: add `LoomyTests` target + shared scheme; extract `PricingCalculator` (rate × hours, solo/group, online/offline, now duplicated in `AddSessionView` and `EditPaymentView`) and test it; test current balance logic. _R5.1_
- [x] **T2a `fix/subject-delete-crash`**: deleting a subject leaves its sessions pointing at the deleted object (no inverse relationship on `Subject`), and reading `session.subject?.name` then crashes (SwiftData assertion) in the Sessions list/detail and Student list/detail. Add `Subject.sessions` with `.nullify` + inverse, introduce `LoomySchemaV1`/`V2` and the migration plan (`swiftdata-migration` skill), repair existing dangling references, and drop the `withKnownIssue` in `BalanceTests`. _Before T6. R3.4_
- [x] **T3 `ci/xcode-tests`**: GitHub Actions running `scripts/check.sh` on PRs to `main`. _After T2. R5.2_
- [x] **T4 `fix/theme-tokens`**: D1; ~6 curated themes with light + dark; contrast test; replace the 16 hardcoded colors; delete asset-catalog theme folders. _After T2. R1_
- [x] **T5 `feat/dashboard-charts`**: land the in-progress Dashboard chart work (selected-month bubble, average line, subject distribution) on theme tokens. _After T4._
- [x] **T6 `feat/payment-model`**: D2 models, `Decimal`, `PaymentAllocator`, V2→V3 migration with balance-invariant test. _After T2. R2.1–R2.3, R2.6, R2.7_
  - Q2 answered (no iCloud in v1), so V3 has no CloudKit constraints.
  - Also fix the pricing bugs found in T2/T4 reviews, since this task moves money to `Decimal`: `EditPaymentView` and `SessionDetailView` overwrite a student's custom price with the subject default; `AddSessionView` rounds prices with `%.0f`; `EditPaymentView` has no hourly rate when hours is 0.
  - Remove the unused `PaymentMethod` enum in `AppEnums.swift` (replaced by the model).
- [x] **T7 `feat/payment-ui`**: record-payment sheet, manage payment methods, student payment history, session paid status, dashboard by method; every amount shown with `FormatStyle.Currency`. Q3 decided: payments always editable. _Notes: session paid status already came with T6; the quick "Paid" field on a session stays and saves payments with no method (shown as "Not recorded" on the dashboard until edited). `AddSubjectView` only has input fields, no `%.0f` display._ _After T6 (and T4 for colors). R2.2, R2.4, R2.5, R3.1_
- [x] **T8 `fix/app-lock`**: D4. _R4.1, R4.2_
  - Lock and privacy cover sit in their own window above sheets and alerts, so the app keeps its place. Turning the lock on asks to authenticate first; a removed passcode turns it off instead of locking the user out.
- [x] **T9 `fix/save-errors`**: D3, remove every `try?` save. _R3.4_
  - Add Student/Subject saved with `try?`; swipe deletes and in-place edits (subject, session, notes) relied on silent autosave. All now save explicitly and show failures.
- [x] **T10 `feat/export-backup`**: D5. _After T6. R3.2, R3.3_
  - Settings › Backup & Export (backup, restore, three CSVs); Share Statement (PDF) on each student. Replaced the old Export button that only printed to the console.
- [ ] **T12 `feat/import-quip`**: bring the existing Quip data (linked spreadsheet tables: students, lessons, payments) into Loomy in one go instead of re-entering it lesson by lesson. _After T10 (uses its backup format). R3.5_
  - Plan: export the Quip spreadsheets (Excel or CSV), map their columns to Loomy's students, subjects, sessions and payments, and convert them into a Loomy backup file that **Restore from Backup** loads. The data never leaves the device; the converter is tested against a sample export.
  - The converter reports, before anything is restored, the totals per student (sessions, owed, paid, balance) so they can be checked against Quip, and lists any rows it could not read instead of skipping them silently.
  - Q4 first: which approach, and a sample export to design the column mapping.
- [ ] **T11 `chore/release-prep`**: accessibility pass, RTL check, privacy manifest, app icon, screenshots in README, TestFlight. _Last. R4.3, R5.3_
  - From T4/T5 reviews: a high-contrast token set for iOS Increase Contrast (light pairs sit at ~4.5:1); check the calendar's selected date in dark mode (white on light accent?); per-palette accent for UIKit alerts and menus (`AccentColor` is always Loomy teal); see the Subjects ring and month bubble on a device.
  - Done in the T11 PR: privacy manifest; placeholder app icon (light, dark, tinted); Increase Contrast palettes at 7:1 (tested); Dynamic Type for small badges; VoiceOver selection state in Add Session; Clear All Data works (asks twice, offers a backup, one save); version read from the build; README screenshots and update; Face ID text; RTL checked in the Simulator (forced right-to-left), selected calendar date in dark mode checked.
  - Still open: TestFlight needs a paid Apple Developer account (steps in `docs/release.md`); per-palette accent for UIKit alerts; a VoiceOver and device pass on a real iPhone.
- [ ] **T13 `feat/loomy-pro`**: free up to 5 students, then a one-time Loomy Pro purchase for unlimited students. _After the QA run and a real iPhone pass; before the App Store release. R6_
  - Free includes every feature and unlimited subjects, sessions and payments; only adding a student past the limit asks for Pro. The limit check is a plain type with unit tests, not logic in a view.
  - StoreKit 2, one non-consumable product, no server and no account. Build and test it with a StoreKit configuration file in Xcode, which needs no paid Apple account: buy, cancel, pending approval, refund, restore, offline.
  - One upgrade page (what you get, the price as the App Store returns it, Buy, Restore Purchases), opened from Add Student at the limit and from Settings.
  - Before submitting: join the Apple Developer Program (99 USD a year), sign the Paid Apps Agreement with bank and tax details, apply for the Small Business Program (15% instead of 30%), publish privacy policy and support pages, try it with a few tutors through TestFlight.
  - No subscription at first: without a server there is no running cost to cover. Revisit it if sync is added.
  - Q5 first: final price, EU availability, and whether the repository stays public.
- [ ] **T14 `feat/ipad-layout`**: make Loomy feel at home on iPad. _After the QA run; before the App Store release. R5.4_
  - The app already builds and runs on iPad (one app, one App Store page). Seen on an iPad simulator on 2026-12-18: the tabs move to the top and the dashboard works in both directions, but cards and rows stretch across the whole screen, and the Sessions calendar shows days of the months before and after next to the current one.
  - Fix the Sessions calendar so only one month shows.
  - Keep content at a comfortable reading width.
  - Students: the list on the left and the chosen student on the right; one column when the window is narrow.
  - Check every screen, sheet and form in portrait, landscape and a narrow window, light and dark, and add iPad checks to `docs/qa/test-plan.md`. Settings, the forms and the student page have not been looked at on iPad yet.
  - App Store: iPad screenshots are needed too.
  - Not included: syncing between iPhone and iPad (Q2, later). Each device keeps its own data, and restoring a backup replaces what is there instead of combining it, so say this clearly to people who use both.
