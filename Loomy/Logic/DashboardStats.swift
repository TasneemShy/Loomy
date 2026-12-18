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
    let amount: Decimal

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
