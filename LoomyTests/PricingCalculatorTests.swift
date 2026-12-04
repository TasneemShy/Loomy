import Foundation
import Testing
@testable import Loomy

struct PricingCalculatorTests {
    // Distinct rates so picking the wrong one can never give the right answer by accident.
    let rates = SubjectRates(offlineSolo: 100, onlineSolo: 80, offlineGroup: 70, onlineGroup: 50)

    @Test("One student is solo; two or more is a group", arguments: [
        (0, false), (1, false), (2, true), (5, true),
    ])
    func groupThreshold(studentCount: Int, expected: Bool) {
        #expect(PricingCalculator.isGroup(studentCount: studentCount) == expected)
    }

    @Test("Each format/location picks its own hourly rate", arguments: [
        (false, 1, 100.0), // offline solo
        (true, 1, 80.0),   // online solo
        (false, 3, 70.0),  // offline group
        (true, 3, 50.0),   // online group
    ])
    func hourlyRate(isOnline: Bool, studentCount: Int, expected: Double) {
        #expect(PricingCalculator.hourlyRate(for: rates, isOnline: isOnline, studentCount: studentCount) == expected)
    }

    @Test func sessionPriceIsHourlyRateTimesHours() {
        #expect(PricingCalculator.sessionPrice(for: rates, isOnline: false, studentCount: 1, hours: 1.5) == 150)
        #expect(PricingCalculator.sessionPrice(for: rates, isOnline: true, studentCount: 2, hours: 2) == 100)
    }

    @Test func sessionPriceKeepsCentsInsteadOfRoundingToWholeNumbers() {
        let odd = SubjectRates(offlineSolo: 41.7, onlineSolo: 0, offlineGroup: 0, onlineGroup: 0)
        #expect(PricingCalculator.sessionPrice(for: odd, isOnline: false, studentCount: 1, hours: 1.5) == Decimal(string: "62.55"))
    }

    @Test("A custom price keeps its own hourly rate when hours change", arguments: [
        ("100", 2.0, 3.0, "150"),
        ("90", 1.5, 1.0, "60"),
        ("100", 3.0, 1.0, "33.33"),
        ("100", 0.0, 2.0, "100"), // no hours to scale from: unchanged
    ])
    func rescaledCustomPrice(price: String, from: Double, to: Double, expected: String) {
        #expect(PricingCalculator.rescaledCustomPrice(Decimal(string: price)!, fromHours: from, toHours: to) == Decimal(string: expected)!)
    }

    @Test func zeroHoursCostsNothing() {
        #expect(PricingCalculator.sessionPrice(for: rates, isOnline: false, studentCount: 1, hours: 0) == 0)
    }

    @Test func emptySessionIsPricedAsSolo() {
        #expect(PricingCalculator.hourlyRate(for: rates, isOnline: false, studentCount: 0) == rates.offlineSolo)
    }

    @Test @MainActor func subjectExposesItsRates() {
        let subject = Subject(name: "Java", offlineSolo: 100, onlineSolo: 80, offlineGroup: 70, onlineGroup: 50)
        #expect(subject.rates == rates)
    }
}
