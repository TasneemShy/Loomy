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

/// The one solid label on a row, so payment stands out from the soft category badges.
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
        .font(.caption2.bold()) // scales with Dynamic Type
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .foregroundStyle(theme.surface)
        .background(status == .paid ? theme.success : theme.danger, in: Capsule())
    }
}
