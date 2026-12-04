//
//  PricingCalculator.swift
//  Loomy
//

import Foundation

/// The four hourly rates a subject charges, as a value type so pricing can be computed off the main actor.
nonisolated struct SubjectRates: Equatable, Sendable {
    var offlineSolo: Double
    var onlineSolo: Double
    var offlineGroup: Double
    var onlineGroup: Double
}

nonisolated enum PricingCalculator {
    /// More than one student in a session makes it a group session.
    static func isGroup(studentCount: Int) -> Bool {
        studentCount > 1
    }

    static func hourlyRate(for rates: SubjectRates, isOnline: Bool, studentCount: Int) -> Double {
        switch (isOnline, isGroup(studentCount: studentCount)) {
        case (true, true): rates.onlineGroup
        case (true, false): rates.onlineSolo
        case (false, true): rates.offlineGroup
        case (false, false): rates.offlineSolo
        }
    }

    /// The default price one student is charged for a session: hourly rate × hours.
    static func sessionPrice(for rates: SubjectRates, isOnline: Bool, studentCount: Int, hours: Double) -> Double {
        hourlyRate(for: rates, isOnline: isOnline, studentCount: studentCount) * hours
    }
}

extension Subject {
    var rates: SubjectRates {
        SubjectRates(
            offlineSolo: offlineSoloRate,
            onlineSolo: onlineSoloRate,
            offlineGroup: offlineGroupRate,
            onlineGroup: onlineGroupRate
        )
    }
}
