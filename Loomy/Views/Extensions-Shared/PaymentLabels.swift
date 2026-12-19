//
//  PaymentLabels.swift
//  Loomy
//
//  How the app says what is paid and what is owed. One wording and one look on every screen.
//

import SwiftUI

extension PaymentStatus {
    /// "Paid", or what is missing as a minus amount: "-₪60".
    func label(agreed: Decimal, currency: Currency) -> String {
        switch self {
        case .paid: String(localized: "Paid")
        case .partial(let remaining): (-remaining).formatted(currency: currency)
        case .unpaid: (-agreed).formatted(currency: currency)
        }
    }

    /// The same in words, for VoiceOver, which can't show color.
    func spokenLabel(agreed: Decimal, currency: Currency) -> String {
        switch self {
        case .paid: String(localized: "Paid")
        case .partial(let remaining): String(localized: "\(remaining.formatted(currency: currency)) left to pay")
        case .unpaid: String(localized: "\(agreed.formatted(currency: currency)) left to pay")
        }
    }
}

extension PaymentMethod {
    /// Stands in for the method of a payment saved without one.
    nonisolated static var missingName: String { String(localized: "Not recorded") }
}

extension Student {
    /// "-₪80" when the student owes, "+₪140" when they paid ahead, "₪0" when even.
    func balanceLabel(currency: Currency) -> String {
        balance.formatted(currency: currency, showsPlus: true)
    }

    /// The same in words, for VoiceOver, which can't show color.
    func spokenBalance(currency: Currency) -> String {
        balance.spokenBalance(currency: currency)
    }
}

extension Decimal {
    /// A balance in words: negative is owed, positive is paid ahead.
    func spokenBalance(currency: Currency) -> String {
        if self < 0 { return String(localized: "Owes \((-self).formatted(currency: currency))") }
        if self > 0 { return String(localized: "Paid \(formatted(currency: currency)) ahead") }
        return String(localized: "Nothing owed")
    }
}

/// Whether a session is paid, or how much is missing.
struct PaymentBadge: View {
    @Environment(\.theme) private var theme
    let status: PaymentStatus
    let agreed: Decimal
    let currency: Currency

    var body: some View {
        HStack(spacing: 3) {
            if status == .paid {
                Image(systemName: "checkmark")
            }
            Text(status.label(agreed: agreed, currency: currency))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status.spokenLabel(agreed: agreed, currency: currency))
        .paymentBadgeStyle(status == .paid ? theme.success : theme.danger, theme: theme)
    }
}

/// "₪290 / ₪427.50". One text, so right-to-left layouts can't swap the two amounts.
struct PaidOfPrice: View {
    let paid: Decimal
    let price: Decimal
    let currency: Currency

    var body: some View {
        Text("\(paid.formatted(currency: currency)) / \(price.formatted(currency: currency))")
            .wholeAmount()
            .accessibilityLabel("\(paid.formatted(currency: currency)) paid of \(price.formatted(currency: currency))")
    }
}

extension View {
    /// The soft badge look with an outline, so money stands out from the category badges without a solid fill.
    func paymentBadgeStyle(_ color: Color, theme: ThemeTokens) -> some View {
        font(.caption2.bold()) // scales with Dynamic Type
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(theme.badgeFill(color), in: Capsule())
            .overlay { Capsule().strokeBorder(color, lineWidth: 1) }
    }
}
