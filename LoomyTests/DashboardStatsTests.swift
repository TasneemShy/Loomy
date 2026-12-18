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

    @Test func noSessionsMeansNoSubjects() {
        #expect(DashboardStats.sessionsPerSubject([], noSubjectName: "No subject").isEmpty)
    }
}

private extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        dateInterval(of: .month, for: date)!.start
    }
}
