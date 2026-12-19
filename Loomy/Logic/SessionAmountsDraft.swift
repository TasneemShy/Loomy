//
//  SessionAmountsDraft.swift
//  Loomy
//

import Foundation

/// What was typed for one student in New Session. The price follows the standard one until the tutor types their own;
/// from then on nothing but the tutor changes it.
nonisolated struct SessionAmountsDraft: Equatable, Sendable {
    /// Nil until a price is typed. Empty means the standard price again.
    private(set) var typedPrice: String?
    var paid = ""

    /// The text in the price field. `standard` is nil while no subject is chosen.
    func priceText(standard: Decimal?, locale: Locale = .current) -> String {
        typedPrice ?? standard.map { Money.editingText($0, locale: locale) } ?? ""
    }

    mutating func editPrice(_ text: String, standard: Decimal?, locale: Locale = .current) {
        // A text field also writes back the text it already shows, which is not typing.
        guard text != priceText(standard: standard, locale: locale) else { return }
        typedPrice = text
    }

    /// The price to save, or nil when the text is not an amount.
    func price(standard: Decimal, locale: Locale = .current) -> Decimal? {
        guard let typedPrice, !typedPrice.isEmpty else { return standard }
        return Self.amount(typedPrice, locale: locale).map { Money.rounded($0) }
    }

    /// What was paid now, or nil when the text is not an amount.
    func paidAmount(locale: Locale = .current) -> Decimal? {
        paid.isEmpty ? 0 : Self.amount(paid, locale: locale)
    }

    private static func amount(_ text: String, locale: Locale) -> Decimal? {
        guard let value = Money.parse(text, locale: locale), value >= 0 else { return nil }
        return value
    }
}
