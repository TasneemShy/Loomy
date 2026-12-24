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

    /// The default price one student is charged for a session: hourly rate × hours, rounded to cents.
    /// `ownPricePerHour` is what this student agreed to pay alone; in a group everyone pays the group's price.
    static func sessionPrice(
        for rates: SubjectRates, isOnline: Bool, studentCount: Int, hours: Double, ownPricePerHour: Decimal? = nil
    ) -> Decimal {
        if let ownPricePerHour, !isGroup(studentCount: studentCount) {
            return Money.rounded(ownPricePerHour * Money.decimal(hours))
        }
        return Money.decimal(hourlyRate(for: rates, isOnline: isOnline, studentCount: studentCount) * hours)
    }

    /// A custom price for different hours keeps its own hourly rate (a 100 for 2 h deal becomes 150 for 3 h).
    static func rescaledCustomPrice(_ price: Decimal, fromHours: Double, toHours: Double) -> Decimal {
        guard fromHours > 0 else { return price }
        return Money.rounded(price / Money.decimal(fromHours) * Money.decimal(toHours))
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
