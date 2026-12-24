# Loomy: Requirements

Status: draft, owner-approved direction on 2026-12-04. IDs are referenced from `design.md`, `tasks.md` and PRs.

## Users

A private tutor (one person, one or more iPhones) teaching school and university students one-to-one and in groups,
online and in person, paid per session, in advance or late, by different payment methods.

## R1 Themes and color

- R1.1 Every theme defines the same semantic tokens: background, surface, text, secondary text, accent, success, danger, plus the category colors (online/in person, school/university).
- R1.2 Every theme has a light and a dark variant. The app follows the system appearance unless the theme forces one.
- R1.3 Text/background, text/surface and secondary-text/background pairs reach WCAG AA 4.5:1; accent, icons and chart marks reach 3:1 against their background. A unit test enforces this for every theme.
- R1.4 Changing the theme in Settings updates every visible screen immediately, without restarting.
- R1.5 Views contain no hardcoded colors; all color comes from the theme.
- R1.6 Ship a curated set of about 6 themes (built from `docs/design/palettes.md`) instead of 16 unfinished ones.

## R2 Payments

- R2.1 A payment is its own record: amount, date, payment method, optional note, the student who paid.
- R2.2 Payment methods are a user-editable list (add, rename, reorder, archive), seeded with Cash, PayPal, Bank transfer (trimmed from five on 2026-12-05; the user may revisit the list). Archived methods stay on old payments.
- R2.3 A payment may be linked to specific sessions; unlinked amounts are credit that covers the oldest unpaid sessions first.
- R2.4 Each student shows a balance (owed / in credit) and a payment history.
- R2.5 Session detail shows per-student paid / partly paid / unpaid status derived from payments.
- R2.6 Existing data (`Attendance.amountPaid`) migrates to payments with no change to any balance.
- R2.7 Money is stored as `Decimal` and shown in the selected currency's format.

## R3 Reporting and data safety

- R3.1 Dashboard shows earned vs collected per month, by subject and by payment method.
- R3.2 Export students, sessions and payments as CSV, and a per-student statement as PDF.
- R3.3 Backup and restore of all data to a file (Files app / iCloud Drive).
- R3.4 A failed save is shown to the user; data is never silently dropped.
- R3.5 Existing records kept in spreadsheets (Quip) can be brought into Loomy in one go, with every student's totals matching the source; nothing is re-entered by hand.

## R4 Security and privacy

- R4.1 Optional app lock with Face ID / Touch ID and device-passcode fallback; the user can never be locked out.
- R4.2 The app locks again after going to the background and hides its content in the app switcher.
- R4.3 No data leaves the device except through the user's own export/backup, or when the user taps to call or message a number. Privacy manifest declares this.

## R5 Quality

- R5.1 Unit tests for pricing, balances, payment allocation, migration and theme contrast.
- R5.2 CI builds and tests every PR.
- R5.3 Supports Dynamic Type, VoiceOver labels on charts and custom controls, and right-to-left layout.
- R5.4 Every screen works on iPad in portrait, landscape and a narrow window, without stretched or cut content.

## R6 Loomy Pro

- R6.1 The app is free to download and use with up to 5 students, with every feature included.
- R6.2 One purchase, paid once, removes the limit for good. It can be restored on a new iPhone with the same Apple Account.
- R6.3 Data is never locked. Anyone over the limit (a restored backup, an import, a refund) can still see, edit, delete and export everything; only adding another student needs Pro.
- R6.4 The limit is explained before it is reached, and the price shown always comes from the App Store.

## R7 Languages and other kinds of work

- R7.1 Every text the user meets, the PDF, the CSV files and VoiceOver included, is available in English, Arabic and Hebrew.
- R7.2 Arabic and Hebrew run right to left, and amounts, dates, plurals and typed numbers are correct in each language.
- R7.3 The user can choose their kind of work in Settings, and the app's words follow it everywhere.
- R7.4 Changing the language or the kind of work never changes saved records or amounts.

## R8 Students

- R8.1 A student's name, phone and parent can be changed at any time, without touching their sessions or payments.
- R8.2 Name and phone can be filled in from Contacts. Loomy gets only the contact that was chosen and never asks for access to the rest.
- R8.3 The tutor can call or message the student or the parent from the student's page.
- R8.4 Loomy says so before a second student with the same name is saved, and still allows it.
- R8.5 The student's page stays short however long the history is: money first, then the latest sessions and payments with the rest one tap away, then notes and contact.
- R8.6 A student can have a usual subject. New Session fills it in when they are chosen, and never replaces a subject the tutor picked.
- R8.7 A student can have their own price per hour. It replaces the subject's price in one-to-one lessons; in a group everyone follows the subject's group price. Setting it changes no saved session by itself.

## R9 Sessions

- R9.1 A saved session can be corrected: its subject, students, date, duration and place.
- R9.2 Standard prices follow such a change, also between solo and group. A price set by hand stays.
- R9.3 Taking a student out of a session keeps what they paid, as credit.
- R9.4 Deleting a session, a student or a subject asks first and says what goes with it or stays.
- R9.5 New Session can start from an earlier one: its subject, students, length, place and prices set by hand. The date stays, and what was paid is not copied.
- R9.6 Students taught most recently come first, with a search over all of them. A chosen student always stays in view.
- R9.7 One tap marks a student, or the whole group, as paid in full. The amount follows the price until another one is typed.

## R10 Smart entry

- R10.1 The user can say or type what happened in a lesson, in English, and Loomy fills in the session: subject, students (new ones too), date, length, place and what was paid.
- R10.2 Nothing is saved until the user has seen it and pressed Save, and everything can be changed first. Cancel leaves no trace.
- R10.3 Prices and balances come from the same tested rules as New Session, never from the AI.
- R10.4 Speech and text are processed on the device and are not kept. No server.
- R10.5 Where smart entry can't run, the rest of the app works exactly as before.

## Open questions

- Q1 Is Arabic localization (RTL) required for v1, or only RTL-safe layout? **Decided 2026-12-10: no Arabic in v1.** The app ships in English; layouts stay RTL-safe (R5.3) so Arabic can be added later. **Updated 2026-12-19:** Arabic and Hebrew are planned (T15) and may come before the App Store release, without holding it up.
- Q2 iCloud sync between devices: v1 or later? **Decided 2026-12-04: later.** The V3 schema does not need CloudKit constraints; adding sync later needs its own migration.
- Q3 Should a payment be editable/deletable after a month is "closed", or always? **Decided 2026-12-05: always.** Every payment can be edited or deleted at any time; deleting asks for confirmation. There is no "closed month".
- Q4 Importing the Quip data (T12): a one-time converter that turns the Quip export into a Loomy backup file (quicker, fits this exact data), or an Import screen in the app that reads any spreadsheet with a column-matching step (reusable, more work)? Also needed: an export of the Quip tables (or a copy with made-up names) to see their columns and how the tables link.
- Q5 Selling Loomy (T13): the final price (about 24.99 USD once is the plan, decided 2026-12-18), whether to sell in the EU from the start (a trader's address and contact details are shown there), and whether this repository stays public once the app is sold.
- Q6 Languages (T15): Arabic or Hebrew first, or both together? And who reads each translation before it ships?
- Q7 Smart entry (T21): is it only for Loomy Pro, as planned on 2026-12-20? R6.1 and T13 now promise every feature for free up to 5 students, so that wording must change before the first sale. A few free tries may help people see what it does. Not every iPhone can run it, so the upgrade page must say so before anyone pays.
