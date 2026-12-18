//
//  DashboardStats.swift
//  Loomy
//
//  Numbers behind the Dashboard charts, kept out of the view so they can be tested.
//

import Foundation
import SwiftData

/// The stretch of time the Dashboard adds up.
enum DashboardPeriod: String, CaseIterable, Identifiable {
    case month, year, all

    var id: String { rawValue }

    /// Whether `date` falls in the calendar month or year that `now` is in. Always true for `.all`.
    func contains(_ date: Date, now: Date, calendar: Calendar = .current) -> Bool {
        switch self {
        case .month: calendar.isDate(date, equalTo: now, toGranularity: .month)
        case .year: calendar.isDate(date, equalTo: now, toGranularity: .year)
        case .all: true
        }
    }
}

/// Money received in one calendar month.
struct MonthlyEarning: Identifiable, Equatable {
    /// The first moment of the month.
    let month: Date
    let amount: Decimal

    var id: Date { month }

    /// Short axis label, e.g. "Dec 26".
    var label: String { month.formatted(.dateTime.month(.abbreviated).year(.twoDigits)) }
}

/// A student and their balance: negative when they owe, positive when they paid ahead.
struct StudentBalance: Identifiable {
    let student: Student
    let amount: Decimal

    var id: PersistentIdentifier { student.persistentModelID }
}

/// Hours taught, split by where.
struct HoursSplit: Equatable {
    /// In-person hours.
    var offlineHours = 0.0
    var onlineHours = 0.0

    var totalHours: Double { offlineHours + onlineHours }
}

/// How many sessions were taught for one subject.
struct SubjectSessionCount: Identifiable, Equatable {
    /// The subject's identity, or nil for sessions without a subject.
    let id: PersistentIdentifier?
    let name: String
    let count: Int
}

enum DashboardStats {
    // MARK: - Period

    /// Today's sessions count as taught; from tomorrow on they are only planned.
    static func isTaught(_ date: Date, now: Date, calendar: Calendar = .current) -> Bool {
        date < now || calendar.isDate(date, inSameDayAs: now)
    }

    /// Sessions taught in the period, up to and including today.
    static func sessions(_ sessions: [Session], in period: DashboardPeriod, now: Date, calendar: Calendar = .current) -> [Session] {
        sessions.filter { isTaught($0.date, now: now, calendar: calendar) && period.contains($0.date, now: now, calendar: calendar) }
    }

    /// Attendance at the sessions taught in the period, up to and including today.
    static func attendance(_ records: [Attendance], in period: DashboardPeriod, now: Date, calendar: Calendar = .current) -> [Attendance] {
        records.filter { record in
            guard let date = record.session?.date else { return false }
            return isTaught(date, now: now, calendar: calendar) && period.contains(date, now: now, calendar: calendar)
        }
    }

    /// Payments dated in the period. One dated later in it still counts: paying for a planned session
    /// dates the payment on that session, and the money is already here.
    static func payments(_ payments: [Payment], in period: DashboardPeriod, now: Date, calendar: Calendar = .current) -> [Payment] {
        payments.filter { period.contains($0.date, now: now, calendar: calendar) }
    }

    // MARK: - Balances

    /// Students who owe, largest debt first; ties in name order so the list is stable.
    static func owing(_ students: [Student]) -> [StudentBalance] {
        balances(students) { $0 < 0 }
    }

    /// Students who paid ahead, largest credit first; ties in name order.
    static func paidAhead(_ students: [Student]) -> [StudentBalance] {
        balances(students) { $0 > 0 }
    }

    private static func balances(_ students: [Student], where isIncluded: (Decimal) -> Bool) -> [StudentBalance] {
        students
            .map { StudentBalance(student: $0, amount: $0.balance) }
            .filter { isIncluded($0.amount) }
            .sorted { (abs($0.amount), $1.student.name) > (abs($1.amount), $0.student.name) }
    }

    // MARK: - Quick stats

    /// Hours per student: a 2h session with three students counts as 6h.
    static func hours(of records: [Attendance]) -> HoursSplit {
        records.reduce(into: HoursSplit()) { split, record in
            guard let session = record.session else { return }
            if session.isOnline { split.onlineHours += session.hours } else { split.offlineHours += session.hours }
        }
    }

    static func studentCount(in records: [Attendance]) -> Int {
        Set(records.compactMap { $0.student?.persistentModelID }).count
    }

    static func subjectCount(in sessions: [Session]) -> Int {
        Set(sessions.compactMap { $0.subject?.persistentModelID }).count
    }

    // MARK: - Charts

    /// Money received per month (by payment date), oldest first, for the last `limit` months up to the latest
    /// month with a payment. Months in between with nothing received are 0 so the axis has no gaps.
    static func monthlyEarnings(_ payments: [(date: Date, amount: Decimal)], calendar: Calendar = .current, limit: Int = 12) -> [MonthlyEarning] {
        func startOfMonth(_ date: Date) -> Date { calendar.dateInterval(of: .month, for: date)?.start ?? date }

        let totals = Dictionary(grouping: payments) { startOfMonth($0.date) }
            .mapValues { $0.reduce(Decimal(0)) { $0 + $1.amount } }
        guard let first = totals.keys.min(), let last = totals.keys.max(), limit > 0 else { return [] }

        var months: [MonthlyEarning] = []
        var month = last
        while month >= first, months.count < limit {
            months.append(MonthlyEarning(month: month, amount: totals[month] ?? 0))
            guard let previous = calendar.date(byAdding: .month, value: -1, to: month) else { break }
            month = startOfMonth(previous)
        }
        return months.reversed()
    }

    /// Mean over the months shown (empty months count as 0), or nil when there are none.
    static func averageEarnings(of months: [MonthlyEarning]) -> Decimal? {
        guard !months.isEmpty else { return nil }
        return Money.rounded(months.reduce(Decimal(0)) { $0 + $1.amount } / Decimal(months.count))
    }

    /// Sessions per subject, most taught first; ties in name order so the chart is stable.
    /// Subjects are told apart by identity, so two with the same name stay separate.
    /// Sessions without a subject are grouped under `noSubjectName`.
    static func sessionsPerSubject(_ sessions: [Session], noSubjectName: String) -> [SubjectSessionCount] {
        let grouped = Dictionary(grouping: sessions) { $0.subject?.persistentModelID }
        return grouped
            .map { id, sessions in
                SubjectSessionCount(id: id, name: sessions.first?.subject?.name ?? noSubjectName, count: sessions.count)
            }
            .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
    }

    /// How many ring slices can be told apart in shades of one color.
    static let maxSubjectSlices = 5

    /// The subjects that get their own slice, and how many sessions the rest add up to.
    /// Up to `maxSubjectSlices` subjects are all shown; with more, the last slice stands for the others.
    static func subjectSlices(_ stats: [SubjectSessionCount]) -> (shown: [SubjectSessionCount], others: [SubjectSessionCount]) {
        guard stats.count > maxSubjectSlices else { return (stats, []) }
        return (Array(stats.prefix(maxSubjectSlices - 1)), Array(stats.dropFirst(maxSubjectSlices - 1)))
    }
}

/// Money received through one payment method.
struct MethodTotal: Identifiable, Equatable {
    /// The method's identity, or nil for payments with no method recorded.
    let id: PersistentIdentifier?
    let name: String
    let systemImage: String
    let amount: Decimal
}

extension DashboardStats {
    /// Received per payment method, largest first; ties in name order so the list is stable.
    /// Payments without a method (all those from before T7, and quick "Paid" entries) are grouped
    /// under `unrecordedName`. Archived methods still count: the money came in that way.
    static func receivedByMethod(_ payments: [Payment], unrecordedName: String) -> [MethodTotal] {
        Dictionary(grouping: payments) { $0.method?.persistentModelID }
            .map { id, payments in
                let method = payments.first?.method
                return MethodTotal(
                    id: id,
                    name: method?.name ?? unrecordedName,
                    systemImage: method?.systemImage ?? "questionmark.circle",
                    amount: payments.reduce(0) { $0 + $1.amount }
                )
            }
            .filter { $0.amount != 0 }
            .sorted { ($0.amount, $1.name) > ($1.amount, $0.name) }
    }
}
