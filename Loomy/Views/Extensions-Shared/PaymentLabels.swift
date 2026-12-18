//
//  PaymentLabels.swift
//  Loomy
//
//  How the app says what is paid and what is owed. One wording and one look on every screen.
//

import SwiftUI

extension PaymentStatus {
    /// "Paid", or what is left: "₪60 left".
    func label(agreed: Decimal, currency: Currency) -> String {
        switch self {
        case .paid: String(localized: "Paid")
        case .partial(let remaining): String(localized: "\(remaining.formatted(currency: currency)) left")
        case .unpaid: String(localized: "\(agreed.formatted(currency: currency)) left")
        }
    }
}

extension Student {
    /// "Owes ₪80", "₪140 credit" or "Settled".
    func balanceLabel(currency: Currency) -> String {
        let balance = balance
        if balance < 0 { return String(localized: "Owes \((-balance).formatted(currency: currency))") }
        if balance > 0 { return String(localized: "\(balance.formatted(currency: currency)) credit") }
        return String(localized: "Settled")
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
                Image(systemName: "checkmark").accessibilityHidden(true)
            }
            Text(status.label(agreed: agreed, currency: currency))
        }
        .font(.caption2.bold()) // scales with Dynamic Type
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .foregroundStyle(theme.surface)
        .background(status == .paid ? theme.success : theme.danger, in: Capsule())
    }
}
