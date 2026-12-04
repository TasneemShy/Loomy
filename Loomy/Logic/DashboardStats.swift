//
//  DashboardStats.swift
//  Loomy
//
//  Numbers behind the Dashboard charts, kept out of the view so they can be tested.
//

import Foundation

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
    let name: String
    let count: Int

    var id: String { name }
}

enum DashboardStats {
    /// Paid amounts grouped by the month of their session, oldest first.
    /// A payment whose session was deleted has no date; it is counted in the month of `now` so totals still add up.
    static func monthlyEarnings(_ records: [Attendance], calendar: Calendar = .current, now: Date = .now) -> [MonthlyEarning] {
        let grouped = Dictionary(grouping: records) { record in
            calendar.dateInterval(of: .month, for: record.session?.date ?? now)?.start ?? now
        }
        return grouped
            .map { month, records in MonthlyEarning(month: month, amount: records.reduce(0) { $0 + $1.amountPaid }) }
            .sorted { $0.month < $1.month }
    }

    /// Mean of the months that have earnings, or nil when there are none.
    static func averageEarnings(of months: [MonthlyEarning]) -> Double? {
        guard !months.isEmpty else { return nil }
        return months.reduce(0) { $0 + $1.amount } / Double(months.count)
    }

    /// Sessions per subject, most taught first; ties in name order so the chart is stable.
    /// Sessions without a subject are grouped under `noSubjectName`.
    static func sessionsPerSubject(_ sessions: [Session], noSubjectName: String) -> [SubjectSessionCount] {
        let grouped = Dictionary(grouping: sessions) { $0.subject?.name ?? noSubjectName }
        return grouped
            .map { SubjectSessionCount(name: $0.key, count: $0.value.count) }
            .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
    }
}
