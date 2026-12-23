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
    private var typedPaid = ""
    /// Paid follows the price, also when the price changes later, until an amount is typed.
    private(set) var isPaidInFull = false

    init() {}

    /// A price set by hand earlier, for a session that is repeated.
    init(price: Decimal, locale: Locale = .current) {
        typedPrice = Money.editingText(price, locale: locale)
    }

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

    /// The text in the paid field.
    func paidText(standard: Decimal?, locale: Locale = .current) -> String {
        guard isPaidInFull else { return typedPaid }
        if let typedPrice, !typedPrice.isEmpty { return typedPrice }
        return standard.map { Money.editingText($0, locale: locale) } ?? ""
    }

    mutating func editPaid(_ text: String, standard: Decimal?, locale: Locale = .current) {
        guard text != paidText(standard: standard, locale: locale) else { return }
        isPaidInFull = false
        typedPaid = text
    }

    /// Turning it off leaves nothing paid.
    mutating func setPaidInFull(_ isOn: Bool) {
        isPaidInFull = isOn
        typedPaid = ""
    }

    /// What was paid now, or nil when the text is not an amount.
    func paidAmount(standard: Decimal, locale: Locale = .current) -> Decimal? {
        if isPaidInFull { return price(standard: standard, locale: locale) }
        return typedPaid.isEmpty ? 0 : Self.amount(typedPaid, locale: locale)
    }

    private static func amount(_ text: String, locale: Locale) -> Decimal? {
        guard let value = Money.parse(text, locale: locale), value >= 0 else { return nil }
        return value
    }
}
