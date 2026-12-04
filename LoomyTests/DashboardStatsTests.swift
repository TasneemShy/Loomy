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
        ModelContext(try LoomyStore.makeContainer(inMemory: true))
    }

    @discardableResult
    private func record(on day: Date?, paid: Double, subject: Subject? = nil, in context: ModelContext) -> Attendance {
        var session: Session?
        if let day {
            let newSession = Session(date: day)
            newSession.subject = subject
            context.insert(newSession)
            session = newSession
        }
        let attendance = Attendance(session: session, agreedRate: paid, amountPaid: paid)
        context.insert(attendance)
        return attendance
    }

    @Test func groupsPaymentsByMonthOldestFirst() throws {
        let context = try makeContext()
        let records = [
            record(on: date(2026, 12, 3), paid: 100, in: context),
            record(on: date(2026, 11, 30), paid: 40, in: context),
            record(on: date(2026, 12, 28), paid: 60, in: context),
        ]

        let months = DashboardStats.monthlyEarnings(records, calendar: calendar)

        #expect(months.map(\.month) == [date(2026, 11, 1), date(2026, 12, 1)].map { calendar.startOfMonth($0) })
        #expect(months.map(\.amount) == [40, 160])
    }

    @Test func fillsMonthsWithoutPaymentsWithZero() throws {
        let context = try makeContext()
        let records = [
            record(on: date(2026, 9, 10), paid: 30, in: context),
            record(on: date(2026, 12, 1), paid: 90, in: context),
        ]

        let months = DashboardStats.monthlyEarnings(records, calendar: calendar)

        #expect(months.map(\.amount) == [30, 0, 0, 90])
        #expect(DashboardStats.averageEarnings(of: months) == 30)
    }

    @Test func showsOnlyTheLatestMonthsUpToTheLimit() throws {
        let context = try makeContext()
        let records = [
            record(on: date(2025, 1, 10), paid: 5, in: context),
            record(on: date(2026, 12, 10), paid: 50, in: context),
        ]

        let months = DashboardStats.monthlyEarnings(records, calendar: calendar, limit: 12)

        #expect(months.count == 12)
        #expect(months.first?.month == calendar.startOfMonth(date(2026, 1, 1)))
        #expect(months.last?.amount == 50)
    }

    @Test func monthBoundariesFollowTheCalendarTimeZone() throws {
        let context = try makeContext()
        // 23:30 UTC on 30 Nov is already 1 Dec in Jerusalem (UTC+2).
        let lateNight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30, hour: 23, minute: 30))!
        let records = [record(on: lateNight, paid: 70, in: context)]
        var jerusalem = calendar
        jerusalem.timeZone = TimeZone(identifier: "Asia/Jerusalem")!

        #expect(DashboardStats.monthlyEarnings(records, calendar: jerusalem).first?.month == jerusalem.dateInterval(of: .month, for: lateNight)!.start)
        #expect(jerusalem.component(.month, from: DashboardStats.monthlyEarnings(records, calendar: jerusalem)[0].month) == 12)
    }

    @Test func countsPaymentsWithoutASessionInTheCurrentMonth() throws {
        let context = try makeContext()
        let records = [
            record(on: date(2026, 12, 3), paid: 100, in: context),
            record(on: nil, paid: 25, in: context),
        ]

        let months = DashboardStats.monthlyEarnings(records, calendar: calendar, now: date(2026, 12, 20))

        #expect(months.count == 1)
        #expect(months.first?.amount == 125)
    }

    @Test func monthsWithOnlyUnpaidSessionsShowZero() throws {
        let context = try makeContext()
        let records = [record(on: date(2026, 10, 3), paid: 0, in: context)]

        #expect(DashboardStats.monthlyEarnings(records, calendar: calendar).map(\.amount) == [0])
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

    @Test func noSessionsMeansNoSubjects() {
        #expect(DashboardStats.sessionsPerSubject([], noSubjectName: "No subject").isEmpty)
    }
}

private extension Calendar {
    func startOfMonth(_ date: Date) -> Date {
        dateInterval(of: .month, for: date)!.start
    }
}
