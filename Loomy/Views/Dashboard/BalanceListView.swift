//
//  BalanceListView.swift
//  Loomy
//
//  The students behind "Still owed" and "Paid in advance", opened from those Dashboard cards.
//

import SwiftUI

enum BalanceList: String, Identifiable {
    case owing, paidAhead

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .owing: "Still owed"
        case .paidAhead: "Paid in advance"
        }
    }
}

struct BalanceListView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let list: BalanceList
    let balances: [StudentBalance]
    let currency: Currency
    let onPick: (Student) -> Void

    var body: some View {
        NavigationStack {
            List(balances) { balance in
                Button {
                    onPick(balance.student)
                } label: {
                    HStack(spacing: 12) {
                        Text(balance.student.name)
                            .foregroundStyle(theme.text)
                        Spacer()
                        Text(balance.amount.formatted(currency: currency, showsPlus: true))
                            .bold()
                            .monospacedDigit()
                            .foregroundStyle(balance.amount < 0 ? theme.danger : theme.success)
                            .accessibilityLabel(balance.student.spokenBalance(currency: currency))
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.secondaryText)
                            .accessibilityHidden(true)
                    }
                }
                .listRowBackground(theme.surface)
            }
            .navigationTitle(list.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .applyLoomyTheme()
        }
        .presentationDetents([.medium, .large])
    }
}
