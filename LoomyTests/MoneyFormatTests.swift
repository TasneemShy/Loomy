import Foundation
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
