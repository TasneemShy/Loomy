# Loomy: Design

Implements `requirements.md`. Update this file in the same PR when a design decision changes.

## Current state (2026-12-04 audit)

- All 14 custom themes set `Text` equal to `Background` (contrast 1.00:1); text/surface is below 3:1 in 12 of them. No theme has a dark appearance.
- `LoomyTheme` reads `UserDefaults` directly, so SwiftUI does not redraw when the theme changes. `LoomyApp` keeps its own hand-written light/dark list per theme name.
- 16 hardcoded colors in views.
- Payments are one `Double amountPaid` per `Attendance`; `PaymentMethod` enum exists but is unused. No history, date or method.
- `try? modelContext.save()` in 4 places; no tests; no CI; Face ID has no passcode fallback and never re-locks.

## D1 Theme system (R1)

```swift
struct ThemePalette {            // one per theme, defined in Swift, not in asset catalogs
    let id: AppTheme
    let scheme: ColorScheme?     // nil = follow system; replaces LoomyApp.getColorScheme()
    let light: ThemeTokens
    let dark: ThemeTokens
}
struct ThemeTokens { let background, surface, text, secondaryText, accent, success, danger: Color; /* category colors */ }
```

- The selected theme is an `@Observable ThemeStore` (backed by `@AppStorage("appTheme")`) injected at the root; views read `@Environment(ThemeStore.self)` and the current `colorScheme` to pick `light` or `dark` tokens. Theme changes re-render every screen.
- `Color.theme.*` stays as a thin compatibility layer during migration, then is removed.
- Tokens are defined in Swift (hex) so a unit test can compute contrast for every theme and appearance (R1.3). Asset-catalog theme folders are deleted once migrated.
- Category colors (online/offline etc.) are per-theme too, so they pass contrast in dark mode.

## D2 Payment model (R2)

```
Student 1 ── * Attendance (agreedAmount: Decimal)      what is owed, per session
Student 1 ── * Payment (amount: Decimal, date, note)   what was paid
Payment  * ── 0..1 PaymentMethod (name, systemImage, kind, sortOrder, isArchived)
Payment  * ── * Attendance (optional explicit links)
```

- `PaymentMethod` becomes a `@Model` (user-editable list); the old enum is removed. `kind` (cash, bank, wallet, card, other) drives grouping on the dashboard.
- Deleting a method is not allowed while payments use it; it is archived instead. Deleting a student cascades to payments.
- **Allocation** is computed, not stored: a pure `PaymentAllocator` applies a student's payments to their attendances, explicitly linked ones first, then oldest-unpaid-first. Output per attendance: `paid`, `partial(remaining)`, `unpaid`; per student: `balance = Σ payments − Σ agreed`. Fully unit-tested.
- **Money**: `Decimal` for all new fields; `Attendance.agreedRate: Double` is migrated to `agreedAmount: Decimal`.

### Migration V2 → V3

`LoomySchemaV2` (frozen once T6 starts) → `LoomySchemaV3` with a custom `MigrationStage`. (V1 → V2 is T2a: the `Subject.sessions` inverse and the dangling-subject repair.)
1. Create seed `PaymentMethod`s; add "Cash (migrated)".
2. For every `Attendance` with `amountPaid > 0`: create a `Payment(amount, date: session.date ?? now, method: Cash (migrated), student)` linked to that attendance.
3. Copy `agreedRate` into `agreedAmount`.
Invariant checked by a test: every student's balance is identical before and after.

## D3 Reliability (R3.4)

A small `Persistence.save(_:)` helper that throws, plus a root-level alert presenter. Views call it instead of `try?`.

## D4 App lock (R4)

`LAContext.evaluatePolicy(.deviceOwnerAuthentication)` (biometrics with passcode fallback). Lock state lives in an `AppLockStore`; on `scenePhase == .background` it locks; an overlay hides content while `.inactive`.

## D5 Export and backup (R3.2, R3.3)

CSV via `Transferable` + `ShareLink`; PDF statement via `ImageRenderer`. Backup = versioned JSON of all models through `fileExporter`/`fileImporter`; restore validates the schema version first.

## D6 Testing and CI (R5)

- `LoomyTests` (Swift Testing): `PricingCalculator`, `PaymentAllocator`, migration, theme contrast.
- `scripts/check.sh` builds and tests locally; GitHub Actions runs the same on `macos` runners for every PR. Shared `Loomy` scheme committed.
