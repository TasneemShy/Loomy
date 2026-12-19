import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct DashboardStatsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func makeContext() throws -> ModelContext {
        ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
    }

    private func paid(_ amount: Decimal, on day: Date) -> (date: Date, amount: Decimal) {
        (date: day, amount: amount)
    }

    /// 18 December 2026, noon UTC.
    private var now: Date { date(2026, 12, 18) }

    /// A session on `day` that each of `students` attends for `price`.
    @discardableResult
    private func teach(_ students: [Student], on day: Date, price: Decimal = 100, hours: Double = 1, online: Bool = false,
                       subject: Subject? = nil, in context: ModelContext) -> Session {
        let session = Session(date: day, hours: hours, isOnline: online)
        context.insert(session)
        session.subject = subject
        for student in students {
            context.insert(Attendance(student: student, session: session, agreedAmount: price))
        }
        return session
    }

    private func makeStudents(_ names: String..., in context: ModelContext) -> [Student] {
        names.map { name in
            let student = Student(name: name)
            context.insert(student)
            return student
        }
    }

    // MARK: - Monthly chart

    @Test func groupsPaymentsByMonthOldestFirst() {
        let payments = [
            paid(100, on: date(2026, 12, 3)),
            paid(40, on: date(2026, 11, 30)),
            paid(60, on: date(2026, 12, 28)),
        ]

        let months = DashboardStats.monthlyEarnings(payments, calendar: calendar)

        #expect(months.map(\.month) == [date(2026, 11, 1), date(2026, 12, 1)].map { calendar.startOfMonth($0) })
        #expect(months.map(\.amount) == [40, 160])
    }

    @Test func fillsMonthsWithoutPaymentsWithZero() {
        let payments = [paid(30, on: date(2026, 9, 10)), paid(90, on: date(2026, 12, 1))]

        let months = DashboardStats.monthlyEarnings(payments, calendar: calendar)

        #expect(months.map(\.amount) == [30, 0, 0, 90])
        #expect(DashboardStats.averageEarnings(of: months) == 30)
    }

    @Test func showsOnlyTheLatestMonthsUpToTheLimit() {
        let payments = [paid(5, on: date(2025, 1, 10)), paid(50, on: date(2026, 12, 10))]

        let months = DashboardStats.monthlyEarnings(payments, calendar: calendar, limit: 12)

        #expect(months.count == 12)
        #expect(months.first?.month == calendar.startOfMonth(date(2026, 1, 1)))
        #expect(months.last?.amount == 50)
    }

    @Test func monthBoundariesFollowTheCalendarTimeZone() {
        // 23:30 UTC on 30 Nov is already 1 Dec in Jerusalem (UTC+2).
        let lateNight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 30))!
        var jerusalem = calendar
        jerusalem.timeZone = TimeZone(identifier: "Asia/Jerusalem")!

        let months = DashboardStats.monthlyEarnings([paid(70, on: lateNight)], calendar: jerusalem)
        #expect(jerusalem.component(.month, from: months[0].month) == 12)
        #expect(calendar.component(.month, from: DashboardStats.monthlyEarnings([paid(70, on: lateNight)], calendar: calendar)[0].month) == 11)
    }

    @Test func averageIsRoundedToCents() {
        let months = (1...3).map { MonthlyEarning(month: date(2026, $0, 1), amount: $0 == 1 ? 100 : 0) }
        #expect(DashboardStats.averageEarnings(of: months) == Decimal(string: "33.33"))
    }

    @Test func averageIsNilWithoutDataAndTheMeanOfMonthsOtherwise() {
        #expect(DashboardStats.averageEarnings(of: []) == nil)
        let months = [MonthlyEarning(month: date(2026, 1, 1), amount: 100), MonthlyEarning(month: date(2026, 2, 1), amount: 300)]
        #expect(DashboardStats.averageEarnings(of: months) == 200)
    }

    // MARK: - Period

    @Test func periodsStartAndEndWithTheCalendarMonthAndYear() {
        let firstMoment = calendar.startOfMonth(now)
        let lastMoment = calendar.date(byAdding: DateComponents(month: 1, second: -1), to: firstMoment)!
        let nextMonth = calendar.date(byAdding: .month, value: 1, to: firstMoment)!

        for period in DashboardPeriod.allCases {
            #expect(period.contains(firstMoment, now: now, calendar: calendar))
            #expect(period.contains(lastMoment, now: now, calendar: calendar))
            #expect(period.contains(nextMonth, now: now, calendar: calendar) == (period == .all))
        }
        // Same month of another year is another month.
        #expect(!DashboardPeriod.month.contains(date(2025, 12, 18), now: now, calendar: calendar))
        #expect(DashboardPeriod.year.contains(date(2026, 1, 1), now: now, calendar: calendar))
        #expect(!DashboardPeriod.year.contains(date(2025, 12, 31), now: now, calendar: calendar))
    }

    @Test func periodsFollowTheCalendarTimeZone() {
        // 23:30 UTC on 30 Nov is already 1 Dec in Jerusalem (UTC+2).
        let lateNight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 30))!
        var jerusalem = calendar
        jerusalem.timeZone = TimeZone(identifier: "Asia/Jerusalem")!

        #expect(DashboardPeriod.month.contains(lateNight, now: now, calendar: jerusalem))
        #expect(!DashboardPeriod.month.contains(lateNight, now: now, calendar: calendar))
    }

    @Test(arguments: [(DashboardPeriod.month, 30), (.year, 60), (.all, 100)])
    func earnedCountsOnlySessionsUpToToday(period: DashboardPeriod, expected: Int) throws {
        let context = try makeContext()
        let students = makeStudents("Lina", in: context)
        let laterToday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 23, minute: 59))!
        let tomorrow = calendar.date(from: DateComponents(year: 2026, month: 12, day: 19))!
        let days: [(Date, Decimal)] = [(date(2025, 12, 18), 40), (date(2026, 3, 1), 30), (date(2026, 12, 1), 10),
                                       (laterToday, 20), (tomorrow, 500), (date(2027, 1, 5), 700)]
        for (day, price) in days { teach(students, on: day, price: price, in: context) }
        try context.save()
        let records = try context.fetch(FetchDescriptor<Attendance>())
        let sessions = try context.fetch(FetchDescriptor<Session>())

        let counted = DashboardStats.attendance(records, in: period, now: now, calendar: calendar)

        #expect(counted.totalExpectedEarnings == Decimal(expected))
        #expect(DashboardStats.sessions(sessions, in: period, now: now, calendar: calendar).count == counted.count)
    }

    @Test func receivedCountsPaymentsDatedInThePeriodEvenLaterInIt() throws {
        let context = try makeContext()
        let payments = [(date(2025, 12, 18), 1), (date(2026, 11, 30), 10), (date(2026, 12, 1), 100), (date(2026, 12, 30), 1000)]
            .map { Payment(amount: Decimal($0.1), date: $0.0) }
        payments.forEach(context.insert)

        func received(_ period: DashboardPeriod) -> Decimal {
            DashboardStats.payments(payments, in: period, now: now, calendar: calendar).totalReceived
        }
        #expect(received(.month) == 1100)
        #expect(received(.year) == 1110)
        #expect(received(.all) == 1111)
    }

    // MARK: - Balances

    @Test func owingListsTheLargestDebtFirstAndTiesByName() throws {
        let context = try makeContext()
        let students = makeStudents("Yara", "Adam", "Even", "Ahead", "Noor", in: context)
        for (student, price) in zip(students, [80, 80, 50, 50, 200] as [Decimal]) {
            teach([student], on: date(2026, 12, 1), price: price, in: context)
        }
        for (student, amount) in [(students[2], 50), (students[3], 90), (students[4], 60)] as [(Student, Decimal)] {
            context.insert(Payment(amount: amount, date: date(2026, 12, 2), student: student))
        }
        try context.save()

        let owing = DashboardStats.owing(students)

        #expect(owing.map(\.student.name) == ["Noor", "Adam", "Yara"])
        #expect(owing.map(\.amount) == [-140, -80, -80])
        #expect(owing.reduce(0) { $0 - $1.amount } == students.totalGlobalDebt)

        let ahead = DashboardStats.paidAhead(students)
        #expect(ahead.map(\.student.name) == ["Ahead"])
        #expect(ahead.map(\.amount) == [40])
        #expect(students.totalGlobalExtra == 40)
    }

    @Test func nobodyOwesWithoutStudentsOrSessions() throws {
        let context = try makeContext()
        #expect(DashboardStats.owing([]).isEmpty)
        #expect(DashboardStats.owing(makeStudents("New", in: context)).isEmpty)
    }

    @Test func thisMonthAndTheRestAddUpToEverythingOwed() throws {
        let context = try makeContext()
        let students = makeStudents("Adam", "Yara", "Old", "Even", in: context)
        teach([students[0]], on: date(2026, 11, 30), price: 70, in: context)
        teach([students[0]], on: date(2026, 12, 1), price: 80, in: context)
        teach([students[1]], on: date(2026, 12, 31), price: 90, in: context)
        teach([students[2]], on: date(2025, 6, 1), price: 60, in: context)
        teach([students[3]], on: date(2026, 12, 3), price: 50, in: context)
        context.insert(Payment(amount: 50, date: date(2026, 12, 3), student: students[3]))
        try context.save()

        let split = DashboardStats.owingByMonth(students, now: now, calendar: calendar)

        #expect(split.month.map(\.student.name) == ["Yara", "Adam"])
        #expect(split.month.map(\.amount) == [-90, -80])
        #expect(split.rest.map(\.student.name) == ["Adam", "Old"])
        #expect(split.rest.map(\.amount) == [-70, -60])
        #expect((split.month + split.rest).reduce(0) { $0 - $1.amount } == students.totalGlobalDebt)
    }

    @Test func anUnlinkedPaymentCoversTheOldestDebtBeforeThisMonths() throws {
        let context = try makeContext()
        let students = makeStudents("Adam", in: context)
        teach(students, on: date(2026, 11, 2), price: 100, in: context)
        teach(students, on: date(2026, 12, 2), price: 100, in: context)
        context.insert(Payment(amount: 130, date: date(2026, 12, 5), student: students[0]))
        try context.save()

        let split = DashboardStats.owingByMonth(students, now: now, calendar: calendar)

        #expect(split.month.map(\.amount) == [-70])
        #expect(split.rest.isEmpty)
    }

    @Test func moneyPaidAheadIsTheNewestMoney() throws {
        let context = try makeContext()
        let students = makeStudents("Both", "Older", "Now", in: context)
        teach([students[0]], on: date(2026, 11, 2), price: 50, in: context)
        for (student, amount, day) in [(students[0], 100, date(2026, 11, 2)), (students[0], 30, date(2026, 12, 2)),
                                       (students[1], 40, date(2026, 10, 2)), (students[2], 20, date(2026, 12, 4))] as [(Student, Decimal, Date)] {
            context.insert(Payment(amount: amount, date: day, student: student))
        }
        try context.save()

        let split = DashboardStats.paidAheadByMonth(students, now: now, calendar: calendar)

        #expect(split.month.map(\.amount) == [30, 20])
        #expect(split.rest.map(\.student.name) == ["Both", "Older"])
        #expect(split.rest.map(\.amount) == [50, 40])
        #expect((split.month + split.rest).reduce(0) { $0 + $1.amount } == students.totalGlobalExtra)
    }

    @Test func weeksCoverTheWholeMonthAndNothingElse() {
        let weeks = DashboardStats.weeklyEarnings([
            paid(1000, on: date(2026, 11, 30)), paid(10, on: date(2026, 12, 1)), paid(20, on: date(2026, 12, 7)),
            paid(40, on: date(2026, 12, 8)), paid(80, on: date(2026, 12, 31)), paid(1000, on: date(2027, 1, 1)),
        ], now: now, calendar: calendar)

        #expect(weeks.map(\.label) == ["1–7", "8–14", "15–21", "22–28", "29–31"])
        #expect(weeks.map(\.amount) == [30, 40, 0, 0, 80])
    }

    @Test(arguments: [(2026, 2, "22–28"), (2028, 2, "29"), (2026, 4, "29–30")])
    func theLastWeekEndsWithTheMonth(year: Int, month: Int, last: String) {
        #expect(DashboardStats.weeklyEarnings([], now: date(year, month, 10), calendar: calendar).last?.label == last)
    }

    @Test func allTimeTurnsToYearsPastTwelveMonths() {
        let year = [paid(10, on: date(2026, 1, 5)), paid(20, on: date(2026, 12, 5))]
        #expect(DashboardStats.allEarnings(year, calendar: calendar).count == 12)

        let years = DashboardStats.allEarnings(year + [paid(40, on: date(2025, 12, 31)), paid(5, on: date(2023, 3, 1))], calendar: calendar)
        #expect(years.map(\.label) == ["2023", "2024", "2025", "2026"])
        #expect(years.map(\.amount) == [5, 0, 40, 30])
    }

    // MARK: - Quick stats

    @Test func countsEachStudentAndSubjectOnce() throws {
        let context = try makeContext()
        let students = makeStudents("Lina", "Omar", in: context)
        let java = Subject(name: "Java")
        context.insert(java)
        teach(students, on: date(2026, 12, 1), hours: 2, subject: java, in: context)
        teach([students[0]], on: date(2026, 12, 3), hours: 1.5, online: true, subject: java, in: context)
        teach([students[0]], on: date(2026, 12, 4), in: context)
        try context.save()
        let records = try context.fetch(FetchDescriptor<Attendance>())

        #expect(DashboardStats.studentCount(in: records) == 2)
        #expect(DashboardStats.subjectCount(in: try context.fetch(FetchDescriptor<Session>())) == 1)
    }

    @Test func hoursAreTheTutorsNotTheStudents() throws {
        let context = try makeContext()
        let students = makeStudents("Lina", "Omar", "Sara", in: context)
        let sessions = [
            teach(students, on: date(2026, 12, 1), hours: 2, in: context),
            teach([students[0]], on: date(2026, 12, 3), hours: 1.5, online: true, in: context),
        ]
        try context.save()

        #expect(DashboardStats.hours(of: sessions) == HoursSplit(offlineHours: 2, onlineHours: 1.5))
        #expect(DashboardStats.hours(of: sessions).totalHours == 3.5)
        #expect(students[1].totalHours == 2) // a student's page still shows their own hours
        #expect(DashboardStats.hours(of: []).totalHours == 0)
    }

    // MARK: - Subjects

    @Test func countsSessionsPerSubjectMostTaughtFirst() throws {
        let context = try makeContext()
        let java = Subject(name: "Java")
        let math = Subject(name: "Math")
        let art = Subject(name: "Art")
        [java, math, art].forEach(context.insert)
        let subjects: [Subject?] = [math, java, java, nil, art, math, java]
        let sessions = subjects.map { subject in
            let session = Session()
            session.subject = subject
            context.insert(session)
            return session
        }

        let stats = DashboardStats.sessionsPerSubject(sessions, noSubjectName: "No subject")

        #expect(stats.map(\.name) == ["Java", "Math", "Art", "No subject"])
        #expect(stats.map(\.count) == [3, 2, 1, 1])
        #expect(stats.last?.id == nil)
    }

    @Test func keepsSubjectsWithTheSameNameApart() throws {
        let context = try makeContext()
        let schoolMath = Subject(name: "Math", isUniversity: false)
        let uniMath = Subject(name: "Math", isUniversity: true)
        [schoolMath, uniMath].forEach(context.insert)
        let sessions = [schoolMath, uniMath, uniMath].map { subject in
            let session = Session()
            session.subject = subject
            context.insert(session)
            return session
        }

        let stats = DashboardStats.sessionsPerSubject(sessions, noSubjectName: "No subject")

        #expect(stats.map(\.count) == [2, 1])
        #expect(stats.first?.id == uniMath.persistentModelID)
        #expect(stats.map(\.name) == ["Math (Uni)", "Math (School)"])
    }

    /// The level would not tell them apart, so it is left out.
    @Test func sameNameAndLevelStaysAsTyped() throws {
        let context = try makeContext()
        let sessions = (0..<2).map { _ in
            let session = Session()
            context.insert(session)
            let subject = Subject(name: "Math", isUniversity: true)
            context.insert(subject)
            session.subject = subject
            return session
        }

        #expect(DashboardStats.sessionsPerSubject(sessions, noSubjectName: "No subject").map(\.name) == ["Math", "Math"])
    }

    /// Shades of one color stop being distinct after about five, so the smallest subjects share a slice.
    @Test(arguments: [(1, 1, 0), (5, 5, 0), (6, 4, 2), (10, 4, 6)])
    func groupsTheSmallestSubjectsPastFive(subjects: Int, shown: Int, others: Int) {
        let stats = (0..<subjects).map { SubjectSessionCount(id: nil, name: "S\($0)", count: 20 - $0) }

        let slices = DashboardStats.subjectSlices(stats)

        #expect(slices.shown.count == shown)
        #expect(slices.others.count == others)
        #expect(slices.shown + slices.others == stats) // nothing lost, order kept
    }

    /// In Saudi Arabia the iPhone uses a Hijri calendar, in which 20 November and 5 December 2026 are one month.
    @Test func monthsAreGregorianInEveryRegion() {
        let november = Calendar.gregorianMonths.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 12))!
        let december = Calendar.gregorianMonths.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 12))!
        #expect(Calendar(identifier: .islamicUmmAlQura).isDate(november, equalTo: december, toGranularity: .month))

        #expect(DashboardStats.monthlyEarnings([paid(290, on: november), paid(340, on: december)]).map(\.amount) == [290, 340])
        #expect(!DashboardPeriod.month.contains(november, now: december))
        for style in [Date.FormatStyle.gregorian.month(.abbreviated).year(), .gregorian(date: .abbreviated, time: .omitted)] {
            let text = december.formatted(style.locale(Locale(identifier: "en_SA")))
            #expect(text.contains("Dec") && text.contains("2026"))
        }
    }

    /// Choosing the calendar ourselves must not change how dates look where it is already Gregorian.
    @Test func datesLookTheSameInGregorianRegions() {
        let now = Date.now
        #expect(Calendar.gregorianMonths.firstWeekday == Calendar.current.firstWeekday)
        for identifier in ["en_US", "en_IL", "de_DE", "ar_EG"] {
            let locale = Locale(identifier: identifier)
            let usual = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)
            #expect(now.formatted(.gregorian(date: .abbreviated, time: .omitted).locale(locale)) == now.formatted(usual))
        }
    }

    @Test func noSessionsMeansNoSubjects() {
        #expect(DashboardStats.sessionsPerSubject([], noSubjectName: "No subject").isEmpty)
    }

    @Test func anEmptyPeriodDoesNotClaimThereWereNeverPayments() {
        #expect(DashboardPeriod.allCases.map { $0.noPaymentsText(hasOtherPayments: true) }
            == ["No payments this month.", "No payments this year.", "No payments yet."])
        #expect(DashboardPeriod.allCases.allSatisfy { $0.noPaymentsText(hasOtherPayments: false) == "No payments yet." })
    }
}

private extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        dateInterval(of: .month, for: date)!.start
    }
}
