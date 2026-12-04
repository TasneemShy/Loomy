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
            record(on: date(2025, 12, 1), paid: 10, in: context),
        ]

        let months = DashboardStats.monthlyEarnings(records, calendar: calendar)

        #expect(months.map(\.month) == [date(2025, 12, 1), date(2026, 11, 1), date(2026, 12, 1)].map { calendar.startOfMonth($0) })
        #expect(months.map(\.amount) == [10, 40, 160])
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

        #expect(stats == [
            SubjectSessionCount(name: "Java", count: 3),
            SubjectSessionCount(name: "Math", count: 2),
            SubjectSessionCount(name: "Art", count: 1),
            SubjectSessionCount(name: "No subject", count: 1),
        ])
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
