import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct SubjectSummaryTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jerusalem")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func makeContext() throws -> ModelContext {
        ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
    }

    @discardableResult
    private func teach(_ subject: Subject, on date: Date, hours: Double, prices: [Decimal], in context: ModelContext) -> Session {
        let session = Session(date: date, hours: hours)
        context.insert(session)
        session.subject = subject
        for price in prices {
            context.insert(Attendance(session: session, agreedAmount: price))
        }
        return session
    }

    @Test func aGroupSessionCountsItsHoursOnceAndEveryPrice() throws {
        let context = try makeContext()
        let subject = Subject(name: "Java")
        context.insert(subject)
        teach(subject, on: date(1), hours: 2, prices: [160, 160, 160], in: context)
        teach(subject, on: date(2), hours: 1.5, prices: [Decimal(string: "82.5")!], in: context)

        let summary = SubjectSummary(sessions: subject.sessions, now: date(10), calendar: calendar)

        #expect(summary.sessionCount == 2)
        #expect(summary.hours == 3.5)
        #expect(summary.earned == Decimal(string: "562.5"))
    }

    @Test func countsAllOfTodayButNothingLater() throws {
        let context = try makeContext()
        let subject = Subject(name: "Java")
        context.insert(subject)
        teach(subject, on: date(10, hour: 23), hours: 1, prices: [100], in: context)
        teach(subject, on: date(11, hour: 0), hours: 4, prices: [400], in: context)

        let summary = SubjectSummary(sessions: subject.sessions, now: date(10, hour: 8), calendar: calendar)

        #expect(summary.sessionCount == 1)
        #expect(summary.hours == 1)
        #expect(summary.earned == 100)
    }

    @Test func noSessionsIsAllZero() {
        let summary = SubjectSummary(sessions: [])
        #expect(summary.sessionCount == 0)
        #expect(summary.hours == 0)
        #expect(summary.earned == 0)
    }
}
