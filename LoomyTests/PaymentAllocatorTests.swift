import Foundation
import Testing
@testable import Loomy

struct PaymentAllocatorTests {
    private let day = 86_400.0
    private func date(_ n: Double) -> Date { Date(timeIntervalSince1970: n * 86_400) }

    private func allocate(
        _ charges: [(String, Decimal, Double)],
        _ payments: [(Decimal, Double, [String])]
    ) -> PaymentAllocation<String> {
        PaymentAllocator.allocate(
            charges: charges.map { (id: $0.0, amount: $0.1, date: date($0.2)) },
            payments: payments.map { (amount: $0.0, date: date($0.1), linkedCharges: $0.2) }
        )
    }

    @Test func unlinkedMoneyCoversOldestChargesFirst() {
        let result = allocate([("new", 100, 5), ("old", 100, 1), ("mid", 100, 3)], [(150, 6, [])])

        #expect(result.paid(for: "old") == 100)
        #expect(result.paid(for: "mid") == 50)
        #expect(result.paid(for: "new") == 0)
        #expect(result.status(for: "mid") == .partial(remaining: 50))
        #expect(result.status(for: "new") == .unpaid)
        #expect(result.unusedCredit == 0)
    }

    @Test func linkedPaymentsGoToTheirSessionBeforeOlderOnes() {
        let result = allocate([("old", 100, 1), ("new", 100, 5)], [(100, 6, ["new"])])

        #expect(result.status(for: "new") == .paid)
        #expect(result.status(for: "old") == .unpaid)
    }

    @Test func overpaidLinkedSessionSpillsIntoCredit() {
        let result = allocate([("old", 100, 1), ("new", 100, 5)], [(150, 6, ["new"])])

        #expect(result.paid(for: "new") == 100)
        #expect(result.paid(for: "old") == 50)
    }

    @Test func moneyLeftAfterEveryChargeIsUnusedCredit() {
        let result = allocate([("a", 40, 1)], [(100, 1, ["a"]), (25, 2, [])])

        #expect(result.status(for: "a") == .paid)
        #expect(result.unusedCredit == 85)
    }

    @Test func neverAppliesMoreThanWasPaid() {
        let charges: [(String, Decimal, Double)] = (0..<20).map { ("c\($0)", Decimal($0 * 7 % 50), Double($0 % 6)) }
        let payments: [(Decimal, Double, [String])] = [(33, 1, ["c3", "c9"]), (120, 2, []), (5, 3, ["c19"]), (0, 4, ["c1"])]
        let result = allocate(charges, payments)

        let applied = result.paidByCharge.values.reduce(0, +)
        #expect(applied + result.unusedCredit == 158)
        for (id, amount, _) in charges {
            #expect(result.paid(for: id) <= amount)
        }
    }

    @Test func linksToUnknownChargesAndNegativeAmountsAreIgnored() {
        let result = allocate([("a", 50, 1)], [(30, 1, ["gone"]), (-10, 2, ["a"])])

        #expect(result.paid(for: "a") == 30)
        #expect(result.unusedCredit == 0)
    }

    @Test func zeroPriceIsPaidAndNothingIsUnpaidWithoutCharges() {
        let result = allocate([("free", 0, 1)], [])
        #expect(result.status(for: "free") == .paid)
        #expect(allocate([], [(10, 1, [])]).unusedCredit == 10)
    }

    @Test func sameDayChargesKeepTheirOrder() {
        let result = allocate([("first", 50, 1), ("second", 50, 1)], [(50, 2, [])])
        #expect(result.status(for: "first") == .paid)
        #expect(result.status(for: "second") == .unpaid)
    }
}

struct MoneyTests {
    @Test(arguments: [
        ("62.5", "62.5"), ("62,5", "62.5"), ("1250.75", "1250.75"), (" 100 ", "100"), ("0", "0"),
    ])
    func parsesWhatPeopleType(text: String, expected: String) {
        // Comma-decimal input as typed on a phone set to a European or Arabic-region locale.
        let locale = text.contains(",") ? Locale(identifier: "de_DE") : Locale(identifier: "en_US")
        #expect(Money.parse(text, locale: locale) == Decimal(string: expected))
    }

    @Test(arguments: ["", "abc", "12abc"])
    func rejectsNonNumbers(text: String) {
        #expect(Money.parse(text, locale: Locale(identifier: "en_US")) == nil)
    }

    /// The Arabic keyboard types ٫ in every region; Israel and Egypt used to refuse it.
    @Test(arguments: ["he_IL", "en_IL", "ar_EG", "ar_SA", "ar_AE", "en_US", "de_DE"])
    func readsArabicSeparatorsInEveryRegion(region: String) {
        let locale = Locale(identifier: region)
        #expect(Money.parse("٦٢٫٥", locale: locale) == 62.5)
        #expect(Money.parse("62٫5", locale: locale) == 62.5)
        #expect(Money.parse("١٬٢٥٠٫٧٥", locale: locale) == 1250.75)
        #expect(Money.parse("١٬٢٥٠", locale: locale) == 1250)
        #expect(Money.parse("٦٢٫٥٫١", locale: locale) == nil)
        #expect(Money.parse("٦٢٫٥abc", locale: locale) == nil)
    }

    @Test func convertsLegacyDoublesToCents() {
        #expect(Money.decimal(0.1 + 0.2) == Decimal(string: "0.3"))
        #expect(Money.decimal(62.555) == Decimal(string: "62.56"))
        #expect(Money.decimal(.nan) == 0)
    }

    @Test func editingTextDropsTrailingZeros() {
        let en = Locale(identifier: "en_US")
        #expect(Money.editingText(Decimal(string: "62.50")!, locale: en) == "62.5")
        #expect(Money.editingText(100, locale: en) == "100")
        #expect(Money.editingText(Decimal(string: "1250.75")!, locale: en) == "1250.75")
    }
}
