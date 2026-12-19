//
//  Money.swift
//  Loomy
//
//  Money is Decimal everywhere it is stored (R2.7). These helpers convert at the edges.
//

import Foundation

nonisolated enum Money {
    /// Rounds to `scale` decimal places, half away from zero (how people round prices).
    static func rounded(_ value: Decimal, scale: Int = 2) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }

    /// A Double amount (V2 data, subject rates) as Decimal, rounded to cents so 0.1 + 0.2 style noise is dropped.
    static func decimal(_ value: Double) -> Decimal {
        guard value.isFinite else { return 0 }
        return rounded(Decimal(string: String(format: "%.6f", value)) ?? Decimal(value))
    }

    /// For charts and other APIs that need a Double.
    static func double(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: value).doubleValue
    }

    /// Parses what the user typed ("62.5", "62,5", "1,250.75" in their locale, Arabic-Indic digits too).
    /// The whole text must be a number: "12abc" is nil, not 12.
    static func parse(_ text: String, locale: Locale = .current) -> Decimal? {
        var trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        // The Arabic keyboard types its own separators in every region, but only some regions read them.
        if trimmed.contains("\u{066B}") || trimmed.contains("\u{066C}") {
            let latin = trimmed
                .replacingOccurrences(of: "\u{066C}", with: ",")
                .replacingOccurrences(of: "\u{066B}", with: ".")
                .map { $0.wholeNumberValue.map(String.init) ?? String($0) }.joined()
            return parse(latin, locale: Locale(identifier: "en_US"))
        }
        // "62,5" in a locale that groups with "," is a decimal typed the other way, not 625:
        // a grouping separator must be followed by exactly three digits.
        if let grouping = locale.groupingSeparator, let decimal = locale.decimalSeparator, !grouping.isEmpty,
           trimmed.contains(grouping), !trimmed.contains(decimal) {
            let groups = trimmed.components(separatedBy: grouping).dropFirst()
            if groups.count == 1, let last = groups.first, last.count != 3 {
                trimmed = trimmed.replacingOccurrences(of: grouping, with: decimal)
            }
        }
        for candidate in [locale, Locale(identifier: "en_US_POSIX")] {
            let formatter = NumberFormatter()
            formatter.locale = candidate
            formatter.numberStyle = .decimal
            formatter.generatesDecimalNumbers = true
            formatter.isLenient = false
            if let number = formatter.number(from: trimmed) as? NSDecimalNumber {
                return number.decimalValue
            }
        }
        return nil
    }

    /// Text to prefill an amount field: no trailing zeros ("62.5", "100").
    static func editingText(_ value: Decimal, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
    }
}

extension Decimal {
    /// The amount in the user's currency, without cents when there are none ("₪100", "₪62.50").
    /// Narrow symbols, so dollars are "$" and not "US$" outside the United States.
    func formatted(currency: Currency, showsPlus: Bool = false, locale: Locale = .current) -> String {
        let hasCents = Money.rounded(self, scale: 0) != Money.rounded(self)
        return formatted(.currency(code: currency.name)
            .presentation(.narrow)
            .sign(strategy: showsPlus ? .always(showZero: false) : .automatic)
            .precision(.fractionLength(hasCents ? 2 : 0))
            .locale(locale))
            // Arabic regions keep the country letters even in the narrow form.
            .replacingOccurrences(of: "US$", with: "$")
            .replacingOccurrences(of: "UK£", with: "£")
    }
}
