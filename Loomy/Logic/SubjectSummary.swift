//
//  SubjectSummary.swift
//  Loomy
//
//  What was taught in one subject so far, for the top of the Edit Subject page.
//

import Foundation

struct SubjectSummary: Equatable {
    let sessionCount: Int
    /// Hours taught: a 2 h group session is 2 h, however many students came.
    let hours: Double
    /// What the sessions cost the students, paid or not ("Earned" on the Dashboard).
    let earned: Decimal

    /// Counts sessions up to the end of today; later ones are planned, not taught.
    init(sessions: [Session], now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? now
        let taught = sessions.filter { $0.date < tomorrow }
        sessionCount = taught.count
        hours = taught.reduce(0) { $0 + $1.hours }
        earned = taught.flatMap(\.attendanceRecords).totalExpectedEarnings
    }
}
