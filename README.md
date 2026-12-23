# Loomy

[![CI](https://github.com/TasneemShy/Loomy/actions/workflows/ci.yml/badge.svg)](https://github.com/TasneemShy/Loomy/actions/workflows/ci.yml)
[![Logic coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FTasneemShy%2FLoomy%2Fbadges%2Fcoverage.json)](#tests-and-coverage)

An iOS app for private tutors to manage students, sessions and earnings in one place, built with **SwiftUI**, **SwiftData** and **Swift Charts**.

I built Loomy because I tutor university students in programming, and my classes outgrew the Excel sheet I used to track them: individual and group sessions, online and in-person rates per subject, and students who pay per session, in advance or late.

<p align="center">
  <img src="docs/screenshots/dashboard.png" width="200" alt="Dashboard">
  <img src="docs/screenshots/student.png" width="200" alt="Student detail">
  <img src="docs/screenshots/calendar.png" width="200" alt="Sessions calendar">
  <img src="docs/screenshots/settings.png" width="200" alt="Settings">
</p>

## What it does

- **Students**: add a student by hand or from Contacts (Loomy sees only the contact you choose), edit their details at any time, and call, message or WhatsApp them or a parent. Each page shows notes, hours online and in person, and a running balance: what they still owe, or have paid in advance.
- **Payments**: record what a student paid, by a method you choose (cash, PayPal, bank transfer or your own), against the sessions it covers. Money paid in advance covers the oldest unpaid sessions first, and each session shows whether it is paid or how much is missing.
- **Subjects with flexible pricing**: each subject has four hourly rates (solo or group × online or in person). A new session fills in each student's price from the right rate × hours, and a price you type yourself is kept. A student can have a usual subject and their own price per hour. An earlier session can be repeated, and one tap marks it paid in full.
- **Sessions**: one-to-one or group sessions with per-student attendance and payment, shown on a custom calendar that marks the days you taught. Change a saved session's subject or students and its prices follow, while payments are kept.
- **Dashboard**: received, earned, still owed and paid in advance for this month, this year or all time, with lists of who owes and who paid ahead, an earnings chart, a subject breakdown, payments by method and hours taught.
- **Backup & export**: back up everything to one file in Files or iCloud Drive and restore it later; export students, sessions and payments as spreadsheets (CSV); share a PDF statement per student.
- **Settings**: 5 currencies (₪, $, €, £, JD), 6 color palettes with light and dark variants (stronger colors when iOS Increase Contrast is on), and an optional **Face ID lock** with passcode fallback.
- **Private by design**: all data stays on the device (SwiftData). No account, no server, no tracking; the privacy manifest declares that no data is collected.

## Architecture

```mermaid
flowchart TD
    Views["<b>Views</b><br/>SwiftUI screens and charts"]
    Theme["<b>Theme</b><br/>color palettes, contrast-checked"]
    Logic["<b>Logic</b><br/>prices, balances, payment allocation,<br/>dashboard stats, backup, CSV, PDF"]
    Persistence["<b>Persistence</b><br/>versioned schemas, migrations, safe saving"]
    Models["<b>Models</b><br/>SwiftData @Model classes"]
    Store[("SwiftData store,<br/>on the device")]

    Views --> Theme
    Views --> Logic
    Views --> Persistence
    Logic --> Models
    Persistence --> Models
    Models --> Store
```

Screens show data and pass on what the user did. The rules about money live in `Logic`, where they can be tested without a screen.

```
Loomy/
├── Models/            SwiftData @Model classes: Student, Subject, Session, Attendance, Payment, PaymentMethod
├── Persistence/       versioned schemas, migration plan, store setup, saving that never fails silently
├── Logic/             pricing, balances, payment allocation, dashboard stats, forms, phone links, backup, CSV, PDF statements, app lock
├── Theme/             color tokens per palette, contrast-checked (WCAG AA, AAA with Increase Contrast)
├── Views/             Students, Sessions (with LoomyCalendar), Subjects, Payments, Settings, Dashboard, lock screen
└── LoomyApp.swift     model container, theme, app lock and save-error alert
LoomyTests/            Swift Testing: pricing, balances, allocation, migration, forms, theme contrast, backup and export
```

**Data model.** `Attendance` is the join between a `Student` and a `Session`, and it stores the price agreed for that student in that session. What they paid is a separate `Payment`, which can cover one session, several, or none yet. Keeping the two apart is what makes group sessions, partial payments and money paid in advance work:

```mermaid
erDiagram
    SUBJECT |o--o{ SESSION : "taught in"
    SESSION ||--o{ ATTENDANCE : "has"
    STUDENT ||--o{ ATTENDANCE : "takes part"
    STUDENT ||--o{ PAYMENT : "pays"
    PAYMENT_METHOD |o--o{ PAYMENT : "made by"
    ATTENDANCE }o--o{ PAYMENT : "covered by"

    ATTENDANCE {
        Decimal agreedAmount
    }
    PAYMENT {
        Decimal amount
        Date date
    }
```

- Deleting a student or a session cascades to its attendance records. Deleting a subject keeps its past sessions (`.nullify`), so your history is never lost.
- Balances, totals and hours come from the same logic everywhere (`Logic/`), and money is stored as `Decimal`.
- Schema changes go through `VersionedSchema` and a migration plan, each with a test that balances don't change.

## Tech stack

| | |
|---|---|
| UI | SwiftUI |
| Persistence | SwiftData |
| Charts | Swift Charts |
| Contacts | ContactsUI (no access to the address book) |
| Security | LocalAuthentication (Face ID, passcode fallback) |
| Preferences | `@AppStorage` |
| Tests and CI | Swift Testing, GitHub Actions (`scripts/check.sh`) |

## Running it

Requirements: Xcode 26 and iOS 26.2 or later (Simulator or device).

```bash
git clone https://github.com/TasneemShy/Loomy.git
open Loomy/Loomy.xcodeproj
```

Choose an iPhone simulator and press **Run** (⌘R). No configuration or API keys are needed.

To build and run the tests from the command line, as CI does:

```bash
./scripts/check.sh
```

## Tests and coverage

Every code change runs the full test suite on GitHub Actions. The coverage badge counts the code behind the screens: `Logic`, `Models`, `Persistence` and `Theme`. The screens are left out of that number because they are checked by hand, following a [test plan](docs/qa/test-plan.md).

Each [CI run](https://github.com/TasneemShy/Loomy/actions/workflows/ci.yml) lists the coverage per folder, with the screens. To see it yourself:

```bash
RESULT_BUNDLE=build/Check.xcresult ./scripts/check.sh -enableCodeCoverage YES
./scripts/coverage-badge.py build/Check.xcresult
```

## Roadmap

- A layout made for iPad (the app already runs there)
- Import existing records from spreadsheets (T12)
- Arabic and Hebrew (layouts are already right-to-left safe)
- Wording for other people who work alone and charge per session, such as trainers and coaches
- Smart entry: say or type what happened in a lesson, and Loomy fills in the session for you to check and save (English first, on iPhones with Apple Intelligence)
- iCloud sync between devices

## Author

**Tasneem Sheikh Youssef**: [LinkedIn](https://www.linkedin.com/in/tasneem-shy) · [GitHub](https://github.com/TasneemShy)
