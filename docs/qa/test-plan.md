# Loomy: whole-app test plan

Status: **run on 18 and 19 December 2026 against `847eb55`.** Simulator checks: 101 PASS, 13 FAIL, 0 BLOCKED. The eight
iPhone checks are still to do. See [Last run](#last-run). Expected results below describe the app as merged at that commit.

Before the next run, the `manual-qa` agent compares this plan with the code (mode plan), then runs it (mode run).

Requirement ids (R2.4 and so on) come from [requirements.md](../specs/requirements.md).

## How to read it

- Checks are in running order: money, data loss and restore first, looks later, the newest screens last.
- **Where**: `Sim` = the agent does it alone in the iOS Simulator. `iPhone` = needs the owner's real iPhone.
- **Suspected** marks a problem seen while reading the code. It is not confirmed until the check runs.
- Each check ends as PASS, FAIL or BLOCKED, with a screenshot, screen text or exported file as evidence.
- Only made-up data. The Simulator checks use their own simulators, "Loomy QA", "Loomy QA Small" and, for section 16,
  "Loomy QA iPad" (an iPad Pro 13-inch).

## Made-up data

Currency ILS. **M** is the month of the run, **M-1** and **M-2** the months before it.

| Subject | Level | In person solo / group | Online solo / group |
|---|---|---|---|
| Math | School | 100 / 70 | 80 / 60 |
| Java | University | 150 / 110 | 125 / 90 |

| Session | Date | Subject, type, length | Students and price |
|---|---|---|---|
| S1 | 5 M-2 | Math, in person, 1 h | Lina 100 |
| S2 | 10 M-1 | Java, online, 1.5 h | Lina 187.50 |
| S3 | 12 M-1 | Math, in person, 2 h | Lina 140, Omar 140 |
| S4 | 1 M | Java, online, 1 h | Omar 90, Dana 75 (typed by hand instead of 90) |
| S5 | 1 M | Math, online, 0.5 h | Dana 40, with 40 typed in the session's Paid field |

| Payment | Date | From | Amount | Method | For |
|---|---|---|---|---|---|
| P1 | 11 M-1 | Lina | 150 | Cash | no session chosen |
| P2 | 13 M-1 | Lina | 140 | PayPal | S3 |
| P3 | 1 M | Omar | 300 | Bank transfer | no session chosen |
| P4 | 1 M | Dana | 40 | not recorded (comes from S5) | S5 |

Students are "Lina Sample" (phone 050-000-0001, parent "Rana Sample" 050-000-0002), "Omar Sample", "Dana Sample" and
"Noor Sample", who has no sessions or payments.

Expected totals, worked out by hand:

| | Owed for sessions | Paid | Balance shown |
|---|---|---|---|
| Lina | 427.50 | 290 | `-₪137.50` |
| Omar | 230 | 300 | `+₪70` |
| Dana | 115 | 40 | `-₪75` |
| Noor | 0 | 0 | `₪0` |
| **All** | **Earned ₪772.50** | **Received ₪630** | **Still owed ₪212.50, Paid in advance ₪70** |

Cross-check: Received − Earned = Paid in advance − Still owed (both are −142.50).

Right after MON-05 the agent saves this data with Save a Backup as **Baseline**, and restores it before any check that
needs clean data. Larger data sets are made-up backup files written by the agent.

## 1. Money and balances (MON)

| Id | Steps | Expected | Where |
|---|---|---|---|
| MON-01 | Enter all the data above by hand in the app. | Each suggested price matches the table before Dana's is changed: 100, 187.50, 140 each, 90 each, 40. | Sim |
| MON-02 | Open Students and each student. | Balances and paid / owed totals match the table on the list and on the student page. | Sim |
| MON-03 | Open Lina's Session History. | S1 "✓ Paid" (100 / 100), S2 `-₪137.50` (50 / 187.50), S3 "✓ Paid" (140 / 140): the PayPal payment went to S3, and the cash to the oldest sessions. | Sim |
| MON-04 | Open S3 and S4 from Sessions. | Each student's label matches their own page. Omar is paid on both; Dana shows `-₪75` on S4. | Sim |
| MON-05 | Choose All time and read the four dashboard cards. | Received 630, Earned 772.50, Still owed 212.50, Paid in advance 70. Omar's credit does not reduce what others owe. | Sim |
| MON-06 | Record 0.10 and then 0.20 from Noor. | Balance is exactly `+₪0.30`. | Sim |
| MON-07 | Edit P1 from 150 to 100, then back to 150. | Lina's balance goes to `-₪187.50` and S2 to unpaid, then everything returns. Dashboard follows both times. | Sim |
| MON-08 | Change Java's online group rate from 90 to 100. | No old price or balance changes. A new session uses 100. Put the rate back to 90 afterwards. | Sim |
| MON-09 | In S4, change the length from 1 h to 2 h. | Omar becomes 180. Dana's hand-typed 75 becomes 150, not the standard price. Balances follow. | Sim |
| MON-10 | In a session with a typed price, switch Online on and off. | The typed price stays. Standard prices follow the type and return to the same number. | Sim |
| MON-11 | Enter amounts as `62.5`, `62,5`, `1,250.75`, `12abc`, `-5`, `0` and empty, in Record Payment (paste what the keypad can't type). | The first two save 62.50, the third 1,250.75. The others are refused with a clear message, and nothing is saved. | Sim |
| MON-12 | Quit and reopen the app. | Every amount is the same as before. | Sim |

## 2. Deleting and losing data (DEL)

| Id | Steps | Expected | Where |
|---|---|---|---|
| DEL-01 | In Sessions pick the day of S1 (not the newest) and swipe to delete it. Cancel the question once first. | It asks first and names what was paid. S1 is gone; S2 to S5 and their payments are untouched. | Sim |
| DEL-02 | Pick the 1st of M, sort by Subject, delete the first row. | The row that was swiped is the one removed. | Sim |
| DEL-03 | In Students, search "Omar" and delete the only result. Cancel the question once first. | It asks first and names what Omar paid. Omar is deleted and the others stay. | Sim |
| DEL-04 | Sort students by Debt, then by Latest, and delete the second row each time. | The swiped student is the one removed. | Sim |
| DEL-05 | With the normal A to Z list, with two students under one letter, swipe the second one. | Either that exact student is deleted or no delete is offered. Never another student. | Sim |
| DEL-06 | Delete Omar from a correct row. | Omar's payments go too. S3 keeps Lina and her price, and S4 keeps Dana. Nobody else's balance changes. | Sim |
| DEL-07 | Delete S5 (paid in the session), then S3 (paid by P2). | Payments made only for that session go with it. General payments such as P1 and P3 stay as credit. | Sim |
| DEL-08 | Record one payment for two sessions, then delete one of them. | The payment stays and still covers the other session; the rest is credit. | Sim |
| DEL-09 | Delete the subject Math. | It asks first and says the sessions stay. No crash. Sessions, prices and balances stay. Sessions, student pages, dashboard and exports show a "no subject" text. | Sim |
| DEL-10 | Delete a payment by swiping, and another from its edit page. Cancel once first. | Both ask first. Cancel keeps it. After deleting, the amount no longer counts as paid. | Sim |
| DEL-11 | Type student notes, edit a session date, then go to the Home Screen and force-quit. | Both edits are there on reopening. | Sim |
| DEL-12 | Fill in New Student, New Session and Record Payment, and press Cancel. | Nothing is created. | Sim |
| DEL-13 | Install a build from before payments were their own records (`212a61e`), enter students and paid, part-paid and custom-price sessions, then install the new build over it. | Every student, session, total and balance is the same after the update. | Sim |

## 3. Backup, restore, Clear All Data (BAK)

| Id | Steps | Expected | Where |
|---|---|---|---|
| BAK-01 | Save a Backup to Files. | "Backup saved" appears and the file "Loomy Backup <date>" exists. It has 4 students, 5 sessions and 4 payments. Cancelling shows no error. | Sim |
| BAK-02 | Change and delete several things, then restore Baseline. | The question shows the date and 4 / 5 / 4. After confirming, everything matches the totals above, and the extra records are gone. | Sim |
| BAK-03 | Choose a backup, then cancel at the question. | Nothing changes. | Sim |
| BAK-04 | Restore, then save again and compare the two files. | Same records and amounts. Only the creation time differs. | Sim |
| BAK-05 | Restore into a fresh install, then quit and reopen. | All data and payment methods are there, in order, with archived ones still archived and no duplicates. | Sim |
| BAK-06 | Open Lina's page in Students, go to Settings and restore. Go back to Students. Repeat with a session and a subject page open. | No crash, and no page for a record that no longer exists. | Sim |
| BAK-07 | Try to restore: another JSON file, a cut-off backup, one with a missing student, one marked as a newer format, an empty file. | Each is refused with a message that fits. Current data is unchanged each time. | Sim |
| BAK-08 | Clear All Data: Cancel at the first question, then at the second. | Two questions are asked. Nothing is deleted. | Sim |
| BAK-09 | Clear All Data: choose Save a Backup First. | The backup page opens and nothing is deleted. | Sim |
| BAK-10 | Clear All Data and confirm both. Reopen the app. | All records are gone and every screen shows its empty state. Payment methods, currency, theme and App Lock stay. | Sim |
| BAK-11 | Repeat BAK-10 with a student page open in Students. | No crash. | Sim |
| BAK-12 | After BAK-10, restore Baseline. | The totals above are back. | Sim |
| BAK-13 | Restore a made-up file with 60 students, 1,500 sessions and 1,200 payments. Open every tab, scroll, save a backup. | No crash or freeze. With All time chosen, the dashboard totals equal the sums in the file. Waiting times are written down. | Sim |

## 4. Payments and methods (PAY)

| Id | Steps | Expected | Where |
|---|---|---|---|
| PAY-01 | Record a payment and choose two unpaid sessions. | The amount fills with what those two still owe, and follows the choice until an amount is typed. | Sim |
| PAY-02 | Pay more than a chosen session costs. | The session is paid and the rest covers the oldest unpaid session, then shows as credit. | Sim |
| PAY-03 | Edit date, method, sessions and note of a payment from M-2. | All changes are kept. Old payments are never locked. | Sim |
| PAY-04 | Open Record Payment for a student with nothing unpaid. | It says the payment will be paid in advance. The balance shows `+`. | Sim |
| PAY-05 | Record two payments from one student with different methods. | The next new payment starts with the method of the latest one. | Sim |
| PAY-06 | Fresh install: open Payment Methods. | Cash, PayPal and Bank transfer, in that order. | Sim |
| PAY-07 | Add "Card", rename it, change its type, reorder, quit and reopen. | All kept. Record Payment offers the same order. | Sim |
| PAY-08 | Try an empty name, "cash", and the name of an archived method. | Refused with a clear message. | Sim |
| PAY-09 | Archive PayPal, then restore it. | While archived it is not offered for new payments, but P2 still shows PayPal. It comes back at the end of the list. | Sim |
| PAY-10 | Archive an unused method and PayPal; open the menu of each. | Only the unused one can be deleted. | Sim |
| PAY-11 | Archive every method, then record a payment. | It saves as "Not recorded". | Sim |

## 5. Sessions and students (SES, STU)

| Id | Steps | Expected | Where |
|---|---|---|---|
| SES-01 | New Session without a subject, then without a student. | Save stays off until both are chosen. | Sim |
| SES-02 | Choose one student, add a second, then remove one. | The price moves from solo to group rate and back. | Sim |
| SES-03 | Type a price by hand, then change the hours or add a student. | The typed price is not lost without the tutor noticing. | Sim |
| SES-04 | Type `abc` as one student's price, or `-5` as paid, and save. | The message names the student. No part of the session is saved. | Sim |
| SES-05 | Use Quick Add inside New Session. | The student is created and already selected, and what was filled in stays. | Sim |
| SES-06 | Move S5 to another day. | It moves in the calendar, the dots follow, and P4 takes the new date. | Sim |
| SES-07 | Open S3 for Lina, whose payment also covers other sessions (record one first). | The Paid field is off, with the reason shown. | Sim |
| SES-08 | Pick days with and without sessions; change month. | Dots only on days with sessions. The list follows the chosen day, and an empty day says so. New Session starts on the chosen day. | Sim |
| SES-09 | Sort a day with several sessions by Latest, Subject, In person/Online. | The order matches the choice and no session is missing. | Sim |
| SES-10 | Change a saved session's subject, with one student on a price set by hand. | Standard prices become the new subject's. The price set by hand stays. | Sim |
| SES-11 | Add a second student to a solo session, then remove the first one, who paid. | Both move to the group price, then the one left returns to the solo price. Removing asks first, and the money stays on the student's balance. | Sim |
| SES-12 | Choose a subject for a session whose subject was deleted. | The name appears and no price changes. | Sim |
| SES-13 | In New Session, use Repeat a Session with a group lesson, then open it from a student's page. | Subject, students, length and place are filled in. The date stays and nothing is marked paid. From a student's page, only that student's lessons are offered. | Sim |
| SES-14 | With 6 or more students, search for one who is not in the short list and choose them. | The names found show above the keyboard. The chosen student stays in view after the search clears. | Sim |
| SES-15 | Tap Paid in Full, then change the length. Type another paid amount. | Paid follows the price, then the typed amount stays and the mark goes off. | Sim |
| SES-16 | Use All Paid in Full for a group and save. | Each student has a payment equal to their price. | Sim |
| STU-01 | Add a student with every field, one with only a name, and try spaces only. | The first two save, the third can't. Phone and parent show on the row. | Sim |
| STU-02 | Add two students with the same name, one Arabic name, and one very long name. | All are kept apart. Nothing is cut off so badly that it can't be told apart. | Sim |
| STU-03 | Search part of a name in capitals, then text that matches nobody. | The first finds the student. The second makes clear there are no matches. | Sim |
| STU-04 | Sort by Debt and by Latest. | Largest debt first (Lina, Dana, Noor, Omar); most recent session first. | Sim |
| STU-05 | Read the hours on each student page. | Lina 3 in person, 1.5 online, 4.5 total; Omar 2, 1, 3; Dana 0, 1.5, 1.5. | Sim |
| STU-06 | Add a student with a name that is already there, in other capitals or with an extra space. Cancel, then Add Anyway. | Loomy says the name is taken. Cancel goes back to the form; Add Anyway saves. | Sim |
| STU-07 | On a student with sessions and payments, use the pencil to change the name, phone and parent, then open Dashboard and Sessions. | The new details show everywhere. Amounts, sessions and notes are the same. | Sim |
| STU-08 | Choose from Contacts for the student and for the parent: a contact with one number, one with several, and cancel once. | Name and number are filled in, several numbers ask which one, and cancel changes nothing. No permission question. | Sim |
| STU-09 | Call, Messages and WhatsApp for the student and the parent. | The right app opens with the right number. | iPhone |
| STU-10 | Open a student with more than 3 sessions and 3 payments, and one with fewer. Use Show All and Show Less, then edit and delete a payment while all are shown. | The latest 3 show first, and Show All gives the right count and the full list. With 3 or fewer there is no button. Contact comes after the notes. | Sim |
| STU-11 | Give a student a usual subject, then start New Session from their page, and by choosing them in Sessions. Pick another subject, then add a student. | The usual subject is filled in. The one picked by hand stays. | Sim |
| STU-12 | Give a student their own price per hour. In New Session choose only them, change the length, then add a second student. | Alone: their price × hours. In a group: the subject's group price for both. Older sessions keep their amounts. | Sim |
| STU-13 | Type `abc` as the price per hour, then empty it. | A message shows and Save is off; emptied, the subject's price is used again. | Sim |
| STU-14 | Delete a subject that is someone's usual subject. Save a backup, restore it. | The student and their price stay, without a usual subject. Everyone else's usual subject and price come back from the backup. | Sim |

## 6. Subjects and prices (SUB)

| Id | Steps | Expected | Where |
|---|---|---|---|
| SUB-01 | Read the Subjects list. | Both subjects show their level and the four rates in the right places. | Sim |
| SUB-02 | Use a subject with no rates in a new session. | The price is 0 and can be typed. No crash. | Sim |
| SUB-03 | Create two subjects with the same name, one School and one University. | They can be told apart when choosing one, and count separately on the dashboard. | Sim |

## 7. Spreadsheets and PDF (EXP)

| Id | Steps | Expected | Where |
|---|---|---|---|
| EXP-01 | Share the three spreadsheets to Files and add up the columns outside the app. | Students: the totals table above. Sessions: 7 rows, prices add up to 772.50. Payments: 4 rows, 630. Currency is in the column titles. | Sim |
| EXP-02 | Use a name with a comma, quotes and Arabic, a note starting with `=1+1`, and a note with two lines. | Each stays in one cell, readable, and nothing runs as a formula. | Sim |
| EXP-03 | Record a payment, go back to Backup & Export and share again. | The new payment is in the file. | Sim |
| EXP-04 | Share Lina's statement. | The PDF has 3 sessions, 2 payments, 427.50 owed, 290 paid, "Still to pay: ₪137.50". | Sim |
| EXP-05 | Statements for Omar and Noor. | "Paid in advance: ₪70"; and one clean page saying there is nothing yet, "All paid". | Sim |
| EXP-06 | Statement for a student with 60 sessions. | All 60 are there once, pages are numbered, and no row is cut. | Sim |
| EXP-07 | Statement for a student with 45 payments. | Every payment and the totals are visible. | Sim |
| EXP-08 | Share a statement in dark mode with the largest text. | Still black on white at normal size. | Sim |

## 8. App Lock (LCK)

Simulator checks use its simulated Face ID. If that can't be controlled they are BLOCKED and move to the iPhone list.

| Id | Steps | Expected | Where |
|---|---|---|---|
| LCK-01 | Turn App Lock on, and cancel the Face ID question the first time. | It stays off after cancelling and turns on only after a match. | Sim |
| LCK-02 | Quit and reopen. Fail once, cancel once, then match. | Nothing of the app shows before the match. A failure is explained. Cancel does not ask again by itself. | Sim |
| LCK-03 | Go to the Home Screen and come back, also with a half-filled Record Payment open. | It locks each time. After unlocking, the typed text is still there. | Sim |
| LCK-04 | Open the app switcher with the lock on. | No names or amounts are visible. | Sim |
| LCK-05 | Read the screen's accessibility tree while locked. | Only the lock screen is there. | Sim |
| LCK-06 | Turn the lock off, quit and reopen. | It opens without asking. | Sim |

## 9. Currencies (CUR)

| Id | Steps | Expected | Where |
|---|---|---|---|
| CUR-01 | Change to USD, EUR, GBP and JOD, and visit every screen that shows money. | The symbol changes everywhere at once. Numbers stay the same (no conversion), and cents show only when there are any. | Sim |
| CUR-02 | Export and share a statement after changing the currency. | Files and PDF use the new currency. | Sim |
| CUR-03 | Set the region to Israel, Germany and an Arabic region, and look at balances and Record Payment. | Minus and plus signs are readable. Amounts typed the local way are saved correctly. | Sim |

## 10. Themes (THM)

| Id | Steps | Expected | Where |
|---|---|---|---|
| THM-01 | For Loomy, Oceanic, Berry, Earth, Naval and Misty, in light and in dark (12 combinations): Dashboard, Students, a student, Sessions, a session, Subjects, Settings, Record Payment. | Text, labels, badges, charts and buttons are readable. No white or black patches from another theme. | Sim |
| THM-02 | Change theme and appearance in Settings and go straight to each tab. | Every screen changes at once, calendar dots included. No restart. | Sim |
| THM-03 | Set Appearance to Light, then Dark, while the phone is the opposite, then System. | The app follows its own setting, also on sheets and the lock screen; System follows the phone. | Sim |
| THM-04 | Turn on Increase Contrast, in Loomy and Misty, light and dark. | Text gets stronger and nothing disappears. | Sim |
| THM-05 | Quit and reopen. | Theme and appearance are kept. | Sim |

## 11. Text size, VoiceOver, small iPhone (ACC)

| Id | Steps | Expected | Where |
|---|---|---|---|
| ACC-01 | Set the largest accessibility text size and visit every screen and form. | Amounts are never cut. Everything can be reached by scrolling, and buttons can be pressed. | Sim |
| ACC-02 | Read the accessibility labels on every screen. | Every button has a clear name, with attention to the icon-only sort and plus buttons. | Sim |
| ACC-03 | Read the labels of balances, session status and charts. | In words: "Owes ₪137.50", "Paid ₪70 ahead", "₪75 left to pay". Each chart bar gives its month and amount. | Sim |
| ACC-04 | Small iPhone (SE): every screen and form, normal text. | Nothing overlaps or is cut. Save and the typed field stay visible with the keyboard open. | Sim |
| ACC-05 | Small iPhone with the largest text: Dashboard, a student, New Session, Record Payment, the lock screen. | Still usable by scrolling. | Sim |
| ACC-06 | Force right-to-left layout and visit every tab. | The layout mirrors. Amounts and signs still read correctly. | Sim |

## 12. Empty states (EMP)

| Id | Steps | Expected | Where |
|---|---|---|---|
| EMP-01 | Fresh install: open every tab and Payment Methods. | Each explains what is missing. The dashboard shows ₪0, "No payments yet." and "No sessions yet." | Sim |
| EMP-02 | Open New Session with no subjects and no students. | It is clear what to add first, and there is a way forward. | Sim |
| EMP-03 | Open a student with nothing recorded. | "No sessions recorded yet.", "No payments yet." and `₪0`. | Sim |

## 13. Dashboard: charts and numbers (DSH)

All five are read with **All time** chosen.

| Id | Steps | Expected | Where |
|---|---|---|---|
| DSH-01 | Read the Performance chart and tap a bar. | M-1 is 290 and M is 340, with an average of 315. The bubble shows the bar's amount. | Sim |
| DSH-02 | Read Received by Method. | Bank transfer 300, Cash 150, PayPal 140, Not recorded 40, in that order, adding up to 630. | Sim |
| DSH-03 | Read Quick Stats. | 4 students, 5 sessions, 2 subjects. 6 hours: 3 in person, 3 online. A group session counts once, however many students came. | Sim |
| DSH-04 | Read Subjects Breakdown, then add subjects until there are seven with sessions. | Math 3 (60%), Java 2 (40%). With seven, small ones are grouped and Show all lists every one; counts add up to all sessions. | Sim |
| DSH-05 | Add payments in two months with an empty month between, and over more than 12 months. | The empty month shows as 0. Up to 12 months there is one bar per month; a longer span shows one bar per year, with an empty year as 0. | Sim |

## 14. Newest screens (NEW)

The dashboard's periods and the lists behind its cards, Edit Subject, and how tabs open.

| Id | Screen | Steps | Expected | Where |
|---|---|---|---|---|
| NEW-01 | Dashboard | Choose This month and tap Still owed. | Dana 75 under "This month", Lina 137.50 under "Other months". Omar and Noor are not listed. The sum is 212.50. | Sim |
| NEW-02 | Dashboard | Pay Lina's debt in full. | Lina leaves the list at once and the totals follow. | Sim |
| NEW-03 | Dashboard | Switch between This month, This year and All time. | This month: Received 340, Earned 205, Still owed 75 with "₪212.50 in total" under it, Paid in advance 70. All time: 630, 772.50, 212.50 and 70. This year: Received and Earned count only dates in this calendar year, worked out again on the day of the run; the two balances are the whole ones. | Sim |
| NEW-04 | Dashboard | Add a payment and a session on the first and last day of a month and of a year. | Each counts in exactly one month and one year. | Sim |
| NEW-05 | Dashboard | Read the Performance chart in each period. | This month: one bar per week (1–7, 8–14 and so on), 340 in the first, no average line. This year and All time: one bar per month, M-1 290 and M 340, average 315, when all three months are in one year. | Sim |
| NEW-06 | Dashboard | Choose a period with no data. | A clear empty message, no broken chart. | Sim |
| NEW-07 | Dashboard | The new sections in 12 theme combinations, largest text, small iPhone, and their labels. | As in THM-01, ACC-01, ACC-03 and ACC-04. | Sim |
| NEW-08 | Edit Subject | Create a subject with four different rates, and use each in a session. | Each price goes to the right type: in person or online, solo or group. | Sim |
| NEW-09 | Edit Subject | Enter `62.5`, `62,5`, Arabic digits, letters, a negative number and nothing. | Valid rates are saved exactly. Others are refused clearly, never saved as 0 in silence. | Sim |
| NEW-10 | Edit Subject | Change rates of a used subject, then leave by Cancel or back, and by Save. | Old sessions keep their price. What is saved matches what the page promises. An empty name can't be saved. | Sim |
| NEW-11 | Edit Subject | The price table with 12 theme combinations, largest text, small iPhone, and its labels. | Each field says which rate it is. Nothing is cut. | Sim |
| NEW-12 | Tabs | Scroll down, or open a detail page and type in it; switch tab and come back. | The list starts from the top. An open detail page stays open, and nothing typed on it is lost. | Sim |

## 15. On your real iPhone (IPH)

Eight short checks for the owner. They never clear or restore anything. **Save a backup first (IPH-01)**, and
don't send screenshots that show real students.

| Id | Steps | Expected | Where |
|---|---|---|---|
| IPH-01 | Save a Backup to iCloud Drive. Look for it in Files. | The file is there with today's date. | iPhone |
| IPH-02 | Write down the four dashboard amounts, install the new version over the old one, choose All time if it is offered, compare. | The same amounts. Nothing is missing. | iPhone |
| IPH-03 | Restore from Backup, choose that file, read the numbers in the question, then press **Cancel**. | The numbers match your app. Nothing changes. | iPhone |
| IPH-04 | Turn on App Lock. Leave and come back, once with Face ID and once with your face covered, using the passcode. | Both open the app. | iPhone |
| IPH-05 | With App Lock on, open the app switcher. | No names or amounts are visible. | iPhone |
| IPH-06 | Send a statement to yourself in the app you use with parents. | It arrives as a PDF with a clear name, and reads well. | iPhone |
| IPH-07 | Open the Payments spreadsheet in Numbers or Excel. | Columns, dates and names are readable, Arabic included. | iPhone |
| IPH-08 | With VoiceOver on: open a student who owes, hear the balance, and reach Save in Record Payment. Then cancel. | Everything is spoken clearly and in a sensible order. | iPhone |

## 16. iPad (IPD)

Run on "Loomy QA iPad" with the made-up data, in portrait and landscape, light and dark. Rotate with the device still on
the screen being checked. "Narrow" means a window the width of an iPhone: on iPadOS 26, the window's size handle
(Windowed Apps in Multitasking settings), dragged as small as it goes.

| Id | Screen | Steps | Expected | Where |
|---|---|---|---|---|
| IPD-01 | Tabs | Open Loomy in landscape, then portrait. | Landscape: a sidebar lists all five tabs. Portrait: the top bar shows the tabs it fits, and its sidebar button opens all five, Settings included. | Sim |
| IPD-02 | Dashboard | Look at each period, with the sidebar open and closed. | Cards and charts sit in one centred column, never stretched across the screen, never under the sidebar. Two cards per row. | Sim |
| IPD-03 | Sessions | Open the Sessions tab and a day with sessions, in both directions. | One month only, no days from the months next to it. The session rows are as wide as the calendar card, centred. | Sim |
| IPD-04 | Students | Open the Students tab, then tap two students one after the other. | List on the left, "Choose a Student" on the right until one is chosen. The chosen student shows on the right, and their row is tinted. Sections opened with Show All close when another student is chosen. | Sim |
| IPD-05 | Students | With a student open on the right, record a payment, edit the student and add a session from their page. | Each sheet opens over the page and saves. The list on the left shows the new balance at once. | Sim |
| IPD-06 | Students | With a student open on the right, delete that student from the list (swipe, then confirm). | The question names the student and the money. After it, "Choose a Student" shows on the right; nothing of the deleted student stays. | Sim |
| IPD-07 | Students | Search, change the sort, and add a new student from the left column. | The list filters and sorts as on iPhone. The new student appears in the list. | Sim |
| IPD-08 | Subjects, Settings | Open Subjects, Edit Subject, Settings, Theme, Payment Methods and Backup & Export. | Each is a centred column, nothing stretched or cut. | Sim |
| IPD-09 | Sheets | Open New Session, New Student, Record Payment, New Subject and a payment method. | Each opens as a centred card that fits the screen; Cancel and Save work. | Sim |
| IPD-10 | Narrow window | Make the window narrow, then wide again, with a student open. | Narrow: one column, as on iPhone, and the open student stays open. Wide again: list and student side by side. Nothing is cut at either size. | Sim |
| IPD-11 | Larger text | Set text to the largest non-accessibility size and the largest accessibility size; look at Students and a student's page. | Names and amounts wrap instead of being cut, in both columns. | Sim |
| IPD-12 | iPhone | On "Loomy QA" and "Loomy QA Small", open each tab and a student. | The same as before T14: tab bar at the bottom, the student's page pushes in and Back returns to the plain list. | Sim |

## Requirements and their checks

| Requirement | Checks |
|---|---|
| R1.1, R1.5 theme tokens, no fixed colors | Seen in THM-01. The rule itself is a code check: unit tests and code review. |
| R1.2 light and dark | THM-01, THM-03 |
| R1.3 contrast | THM-01, THM-04. Exact ratios: unit test in `scripts/check.sh`. |
| R1.4 changes at once | THM-02, THM-05 |
| R1.6 six themes | THM-01 |
| R2.1 payment record | MON-01, MON-07, MON-11, PAY-03, DEL-10 |
| R2.2 payment methods | PAY-05 to PAY-11 |
| R2.3 which sessions a payment covers | MON-03, PAY-01, PAY-02, PAY-04, DEL-07, DEL-08, SES-07 |
| R9 correcting a session, faster New Session | SES-06, SES-10 to SES-16, DEL-01, DEL-07 |
| R2.4 balance and history | MON-02, MON-06, STU-04, ACC-03 |
| R2.5 paid status per student | MON-03, MON-04 |
| R2.6 old data keeps its balances | DEL-13, IPH-02 |
| R2.7 exact amounts and currency | MON-06, MON-11, CUR-01 to CUR-03 |
| R3.1 dashboard | MON-05, DSH-01 to DSH-05, NEW-01 to NEW-07 |
| R3.2 spreadsheets and PDF | EXP-01 to EXP-08, IPH-06, IPH-07 |
| R3.3 backup and restore | BAK-01 to BAK-07, BAK-12, BAK-13, IPH-01, IPH-03 |
| R3.4 nothing lost silently | DEL-01 to DEL-13, BAK-06 to BAK-11, MON-12. A save that fails can't be forced on screen; unit tests cover it. |
| R3.5 Quip import | Not built yet, so not tested. |
| R4.1 lock and passcode | LCK-01, LCK-02, LCK-06, IPH-04. Removing the iPhone's passcode: unit tests only. |
| R4.2 locks again, hidden in switcher | LCK-03 to LCK-05, IPH-05 |
| R4.3 nothing leaves the device | Code check: no network code, and the privacy manifest. Not visible on screen. |
| R5.1, R5.2 tests and CI | `scripts/check.sh` before the run, and the CI result of the tested commit |
| R5.3 text size, VoiceOver, right-to-left | ACC-01 to ACC-06, NEW-07, NEW-11, IPH-08 |
| R5.4 iPad | IPD-01 to IPD-12 |
| No requirement yet (basic use) | SES-01 to SES-09, STU-01 to STU-05, SUB-01 to SUB-03, EMP-01 to EMP-03, MON-08 to MON-10, NEW-08 to NEW-10, NEW-12 |

## Questions for the owner

The run reports what the app does. These decide whether that is right.

1. In New Session, should a price you typed stay when you then change the hours or add a student? The run showed it does not (SES-03, SES-05).
2. Should Total Hours count a 2-hour group of three as 2 hours taught or 6 student hours? **Answered: 2, the hours taught.** Changed and checked in DSH-03.
3. Deleting a student, session or subject does not ask first, though deleting a payment does. Should it ask? **Answered: yes.** All three ask now, and say what happens to the money or the sessions.
4. Students can't be added to a saved session. Is that intended for v1? **Answered: no.** They can since T19. (Changing a student's name and phone came with T17.)
5. A backup does not hold the currency, theme or App Lock setting. Is that fine?

## Last run

18 and 19 December 2026, commit `847eb55`, iOS 26.2 Simulator (iPhone 17 and a small iPhone), made-up data.
`scripts/check.sh` passed with 182 unit tests, and Loomy never crashed.

| Section | PASS | FAIL |
|---|---|---|
| Money and balances (MON) | 12 | 0 |
| Deleting (DEL) | 12 | 1 |
| Backup and restore (BAK) | 12 | 1 |
| Payments and methods (PAY) | 11 | 0 |
| Sessions (SES) | 7 | 2 |
| Students (STU) | 4 | 1 |
| Subjects (SUB) | 3 | 0 |
| Spreadsheets and PDF (EXP) | 7 | 1 |
| App Lock (LCK) | 6 | 0 |
| Currencies (CUR) | 2 | 1 |
| Themes (THM) | 4 | 1 |
| Text size, VoiceOver, small iPhone (ACC) | 2 | 4 |
| Empty states (EMP) | 2 | 1 |
| Dashboard (DSH) | 5 | 0 |
| Newest screens (NEW) | 12 | 0 |
| **All** | **101** | **13** |

Failures, most serious first. "High" means lost data or a wrong amount.

| Check | Serious | What happened |
|---|---|---|
| BAK-06 | High | A student or session page left open while a backup is restored stays open with wrong amounts. A payment recorded on the old student page looks saved but is lost. Clear All Data leaves a student page open too. |
| SES-03, SES-05 | High | In New Session, a typed price goes back to the standard one without notice when the hours change or Quick Add saves a student. 130 was typed and 150 was saved. |
| EXP-07 | Medium | Payments do not continue on a new page. With 45, the title, the student's name, the total paid and the final balance are cut off; with 38, the title is. |
| ACC-01, ACC-05 | Medium | At the largest text on the small iPhone, names vanish from the Students list, amounts split in the middle, and Record Payment hides the session's subject and cuts its amount. The week labels under the dashboard chart are cut too. |
| CUR-03 | Medium | Arabic digits with the Arabic decimal mark are refused when the region is Israel or Egypt. Whole Arabic numbers work, and nothing wrong is saved. |
| DEL-09 | Low | A deleted subject has three names ("DELETED SUBJECT", "Unknown", "No subject") and is always shown as School. |
| EMP-02 | Low | With no subjects, New Session does not say to add one first. |
| STU-03 | Low | A search with no match is a blank page. |
| THM-02 | Low | In Settings, the Currency and Appearance values keep the old color until a restart. |
| ACC-02 | Low | Sort and plus say only "Sort" and "Add". Rate, Paid, Price, Note, the New Student fields and the method name have no label. |
| ACC-06 | Low | Right-to-left: one arrow on Session Details points the wrong way, and the Students list swaps paid and price. |

Not tried: the largest text on a bigger iPhone, editing a saved payment at the largest text or right-to-left, VoiceOver by
ear, and exports in currencies other than ILS and GBP.

## Not covered

A real iPad (the IPD checks use the Simulator), real bank or PayPal transfers (Loomy only records them), iCloud sync (not in v1), the App Store and TestFlight steps,
and long-term battery use.
