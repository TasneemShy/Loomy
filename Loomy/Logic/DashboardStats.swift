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
    func contains(_ date: Date, now: Date, calendar: Calendar = .gregorianMonths) -> Bool {
        switch self {
        case .month: calendar.isDate(date, equalTo: now, toGranularity: .month)
        case .year: calendar.isDate(date, equalTo: now, toGranularity: .year)
        case .all: true
        }
    }

    /// Shown in place of the chart when the period has no payments; "yet" only when there are none at all.
    func noPaymentsText(hasOtherPayments: Bool) -> String {
        guard hasOtherPayments else { return String(localized: "No payments yet.") }
        return switch self {
        case .month: String(localized: "No payments this month.")
        case .year: String(localized: "No payments this year.")
        case .all: String(localized: "No payments yet.")
        }
    }
}

/// Money received in one bar of the chart: a calendar month, a week of one, or a year.
struct MonthlyEarning: Identifiable, Equatable {
    /// The first moment of the month, week or year.
    let month: Date
    let amount: Decimal
    /// "8–14" for a week and "2026" for a year; nil for a month.
    var name: String? = nil

    var id: Date { month }

    /// Short axis label, e.g. "Dec 26".
    var label: String { name ?? month.formatted(.gregorian.month(.abbreviated).year(.twoDigits)) }
}

/// A student and their balance: negative when they owe, positive when they paid ahead.
struct StudentBalance: Identifiable {
    let student: Student
    let amount: Decimal

    var id: PersistentIdentifier { student.persistentModelID }
}

/// Balances split into the part from this month and the part from any other time.
struct BalanceSplit {
    var month: [StudentBalance] = []
    var rest: [StudentBalance] = []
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
    static func isTaught(_ date: Date, now: Date, calendar: Calendar = .gregorianMonths) -> Bool {
        date < now || calendar.isDate(date, inSameDayAs: now)
    }

    /// Sessions taught in the period, up to and including today.
    static func sessions(_ sessions: [Session], in period: DashboardPeriod, now: Date, calendar: Calendar = .gregorianMonths) -> [Session] {
        sessions.filter { isTaught($0.date, now: now, calendar: calendar) && period.contains($0.date, now: now, calendar: calendar) }
    }

    /// Attendance at the sessions taught in the period, up to and including today.
    static func attendance(_ records: [Attendance], in period: DashboardPeriod, now: Date, calendar: Calendar = .gregorianMonths) -> [Attendance] {
        records.filter { record in
            guard let date = record.session?.date else { return false }
            return isTaught(date, now: now, calendar: calendar) && period.contains(date, now: now, calendar: calendar)
        }
    }

    /// Payments dated in the period. One dated later in it still counts: paying for a planned session
    /// dates the payment on that session, and the money is already here.
    static func payments(_ payments: [Payment], in period: DashboardPeriod, now: Date, calendar: Calendar = .gregorianMonths) -> [Payment] {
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
        largestFirst(students.map { StudentBalance(student: $0, amount: $0.balance) }.filter { isIncluded($0.amount) })
    }

    private static func largestFirst(_ balances: [StudentBalance]) -> [StudentBalance] {
        balances.sorted { (abs($0.amount), $1.student.name) > (abs($1.amount), $0.student.name) }
    }

    /// `owing` split in two: what lessons dated in the month of `now` still owe, and the rest of the debt.
    /// Both together are always everything owed, so a short period never hides an older debt.
    static func owingByMonth(_ students: [Student], now: Date, calendar: Calendar = .gregorianMonths) -> BalanceSplit {
        split(owing(students)) { student in
            let allocation = student.allocation
            return student.attendanceRecords.reduce(Decimal(0)) { due, record in
                guard let date = record.session?.date, DashboardPeriod.month.contains(date, now: now, calendar: calendar) else { return due }
                return due + max(record.agreedAmount - allocation.paid(for: record.persistentModelID), 0)
            }
        }
    }

    /// `paidAhead` split in two. Older money is used up first, so what is left over came from the newest payments.
    static func paidAheadByMonth(_ students: [Student], now: Date, calendar: Calendar = .gregorianMonths) -> BalanceSplit {
        split(paidAhead(students)) { student in
            payments(student.payments, in: .month, now: now, calendar: calendar).reduce(0) { $0 + $1.amount }
        }
    }

    private static func split(_ balances: [StudentBalance], monthPart: (Student) -> Decimal) -> BalanceSplit {
        var split = BalanceSplit()
        for balance in balances {
            let part = min(monthPart(balance.student), abs(balance.amount))
            let month = balance.amount < 0 ? -part : part
            split.month.append(StudentBalance(student: balance.student, amount: month))
            split.rest.append(StudentBalance(student: balance.student, amount: balance.amount - month))
        }
        split.month = largestFirst(split.month.filter { $0.amount != 0 })
        split.rest = largestFirst(split.rest.filter { $0.amount != 0 })
        return split
    }

    // MARK: - Quick stats

    /// The tutor's own hours: a 2h session counts as 2h, however many students were there.
    static func hours(of sessions: [Session]) -> HoursSplit {
        sessions.reduce(into: HoursSplit()) { split, session in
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
    static func monthlyEarnings(_ payments: [(date: Date, amount: Decimal)], calendar: Calendar = .gregorianMonths, limit: Int = 12) -> [MonthlyEarning] {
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

    /// Money received in the month of `now`, in weeks counted from the 1st, so the last one can be shorter.
    static func weeklyEarnings(_ payments: [(date: Date, amount: Decimal)], now: Date, calendar: Calendar = .gregorianMonths) -> [MonthlyEarning] {
        guard let month = calendar.dateInterval(of: .month, for: now),
              let dayCount = calendar.range(of: .day, in: .month, for: now)?.count else { return [] }
        return stride(from: 1, through: dayCount, by: 7).compactMap { first in
            let last = min(first + 6, dayCount)
            guard let start = calendar.date(byAdding: .day, value: first - 1, to: month.start),
                  let end = calendar.date(byAdding: .day, value: last, to: month.start) else { return nil }
            let amount = payments.reduce(Decimal(0)) { $1.date >= start && $1.date < end ? $0 + $1.amount : $0 }
            return MonthlyEarning(month: start, amount: amount, name: first == last ? "\(first)" : "\(first)–\(last)")
        }
    }

    /// Everything received: per month, or per year once the months no longer fit the chart.
    static func allEarnings(_ payments: [(date: Date, amount: Decimal)], calendar: Calendar = .gregorianMonths, limit: Int = 12) -> [MonthlyEarning] {
        let months = monthlyEarnings(payments, calendar: calendar, limit: .max)
        guard months.count > limit else { return months }
        return Dictionary(grouping: months) { calendar.component(.year, from: $0.month) }
            .sorted { $0.key < $1.key }
            .map { year, months in
                MonthlyEarning(month: months[0].month, amount: months.reduce(0) { $0 + $1.amount }, name: String(year))
            }
    }

    /// Mean over the months shown (empty months count as 0), or nil when there are none.
    static func averageEarnings(of months: [MonthlyEarning]) -> Decimal? {
        guard !months.isEmpty else { return nil }
        return Money.rounded(months.reduce(Decimal(0)) { $0 + $1.amount } / Decimal(months.count))
    }

    /// Sessions per subject, most taught first; ties in name order so the chart is stable.
    /// Subjects are told apart by identity, so two with the same name stay separate,
    /// with the level added where it tells them apart: "Math (Uni)" and "Math (School)".
    /// Sessions without a subject are grouped under `noSubjectName`.
    static func sessionsPerSubject(_ sessions: [Session], noSubjectName: String) -> [SubjectSessionCount] {
        let grouped = Dictionary(grouping: sessions) { $0.subject?.persistentModelID }
        let levels = Dictionary(grouping: grouped.values.compactMap { $0.first?.subject }, by: \.name)
            .mapValues { Set($0.map(\.isUniversity)) }
        func name(of subject: Subject?) -> String {
            guard let subject else { return noSubjectName }
            guard levels[subject.name]?.count == 2 else { return subject.name }
            return subject.isUniversity ? String(localized: "\(subject.name) (Uni)") : String(localized: "\(subject.name) (School)")
        }
        return grouped
            .map { id, sessions in
                SubjectSessionCount(id: id, name: name(of: sessions.first?.subject), count: sessions.count)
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
