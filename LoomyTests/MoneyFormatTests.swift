import Foundation
import SwiftData
import Testing
@testable import Loomy

struct MoneyFormatTests {
    /// Regions outside the US write dollars as "US$" unless the narrow symbol is asked for.
    @Test(arguments: ["en_US", "en_GB", "en_IL", "en_AU", "en_CA", "he_IL", "ar_IL"])
    func dollarsAreNeverUSDollars(region: String) {
        let text = Decimal(100).formatted(currency: .usd, locale: Locale(identifier: region))
        #expect(text.contains("$"))
        #expect(!text.contains("US"), "\(region): \(text)")
    }

    @Test(arguments: [(Currency.ils, "₪"), (.eur, "€"), (.gbp, "£")])
    func otherCurrenciesKeepTheirSymbol(currency: Currency, symbol: String) {
        #expect(Decimal(100).formatted(currency: currency, locale: Locale(identifier: "en_IL")) == "\(symbol)100")
    }

    @Test func poundsHaveNoCountryLettersInArabic() {
        let text = Decimal(100).formatted(currency: .gbp, locale: Locale(identifier: "ar_IL"))
        #expect(text.contains("£"))
        #expect(!text.contains("UK"))
    }

    @Test func centsShowOnlyWhenThereAreAny() {
        let locale = Locale(identifier: "en_IL")
        #expect(Decimal(100).formatted(currency: .usd, locale: locale) == "$100")
        #expect(Decimal(string: "62.5")!.formatted(currency: .usd, locale: locale) == "$62.50")
    }
}

struct PaymentLabelTests {
    private func money(_ amount: Decimal) -> String { amount.formatted(currency: .ils) }

    @Test func statusSaysPaidOrWhatIsMissing() {
        #expect(PaymentStatus.paid.label(agreed: 160, currency: .ils) == "Paid")
        #expect(PaymentStatus.partial(remaining: 60).label(agreed: 160, currency: .ils) == "-₪60")
        #expect(PaymentStatus.unpaid.label(agreed: 160, currency: .ils) == "-₪160")
    }

    @Test func balanceSaysWhoOwesWhom() throws {
        let container = try ModelContainer(for: Schema(versionedSchema: LoomySchemaV4.self),
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let student = Student(name: "Lina")
        let session = Session()
        context.insert(student)
        context.insert(session)
        #expect(student.balanceLabel(currency: .ils) == "₪0")

        context.insert(Attendance(student: student, session: session, agreedAmount: 100))
        #expect(student.balanceLabel(currency: .ils) == "-₪100")
        #expect(student.spokenBalance(currency: .ils) == "Owes \(money(100))")

        context.insert(Payment(amount: 150, date: .now, student: student, method: nil))
        #expect(student.balanceLabel(currency: .ils) == "+₪50")
        #expect(student.spokenBalance(currency: .ils) == "Paid \(money(50)) ahead")
    }

    /// The saved raw value "JD" is never shown next to amounts that say "JOD".
    @Test func everyCurrencyIsShownTheWayItsAmountsAre() {
        #expect(Currency.allCases.map(\.pickerLabel) == ["₪ (ILS)", "$ (USD)", "€ (EUR)", "£ (GBP)", "JOD"])
        #expect(Currency(rawValue: "JD") == .jod)
        for currency in Currency.allCases {
            #expect(Decimal(5).formatted(currency: currency).contains(currency.symbol))
        }
    }
}
