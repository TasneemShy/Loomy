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
