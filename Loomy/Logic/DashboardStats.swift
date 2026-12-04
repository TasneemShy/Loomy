//
//  DashboardStats.swift
//  Loomy
//
//  Numbers behind the Dashboard charts, kept out of the view so they can be tested.
//

import Foundation
import SwiftData

/// Money received in one calendar month.
struct MonthlyEarning: Identifiable, Equatable {
    /// The first moment of the month.
    let month: Date
    let amount: Double

    var id: Date { month }

    /// Short axis label, e.g. "Dec 26".
    var label: String { month.formatted(.dateTime.month(.abbreviated).year(.twoDigits)) }
}

/// How many sessions were taught for one subject.
struct SubjectSessionCount: Identifiable, Equatable {
    /// The subject's identity, or nil for sessions without a subject.
    let id: PersistentIdentifier?
    let name: String
    let count: Int
}

enum DashboardStats {
    /// Paid amounts per month, oldest first, for the last `limit` months up to the latest month with data.
    /// Months in between with nothing paid are included as 0 so the axis has no gaps and the average is honest.
    /// A payment whose session was deleted has no date; it is counted in the month of `now` so totals still add up.
    static func monthlyEarnings(_ records: [Attendance], calendar: Calendar = .current, now: Date = .now, limit: Int = 12) -> [MonthlyEarning] {
        func startOfMonth(_ date: Date) -> Date { calendar.dateInterval(of: .month, for: date)?.start ?? date }

        let totals = Dictionary(grouping: records) { startOfMonth($0.session?.date ?? now) }
            .mapValues { $0.reduce(0) { $0 + $1.amountPaid } }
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
    static func averageEarnings(of months: [MonthlyEarning]) -> Double? {
        guard !months.isEmpty else { return nil }
        return months.reduce(0) { $0 + $1.amount } / Double(months.count)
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
}
