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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let list: BalanceList
    let balances: BalanceSplit
    let period: DashboardPeriod
    let currency: Currency
    let onPick: (Student) -> Void

    var body: some View {
        NavigationStack {
            List {
                if period == .month {
                    if !balances.month.isEmpty {
                        Section("This month") { rows(balances.month) }
                    }
                    if !balances.rest.isEmpty {
                        Section("Other months") { rows(balances.rest) }
                    }
                } else {
                    rows(balances.rest)
                }
            }
            .navigationTitle(list.title)
            .readableWidth()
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

    private func rows(_ balances: [StudentBalance]) -> some View {
        ForEach(balances) { balance in
            Button {
                onPick(balance.student)
            } label: {
                LargeTextStack(spacing: 12) {
                    Text(balance.student.name)
                        .foregroundStyle(theme.text)
                    RowSpacer()
                    Text(balance.amount.formatted(currency: currency, showsPlus: true))
                        .bold()
                        .monospacedDigit()
                        .wholeAmount()
                        .foregroundStyle(balance.amount < 0 ? theme.danger : theme.success)
                        .accessibilityLabel(balance.amount.spokenBalance(currency: currency))
                    if !dynamicTypeSize.isAccessibilitySize {
                        Image(systemName: "chevron.forward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.secondaryText)
                            .accessibilityHidden(true)
                    }
                }
            }
            .listRowBackground(theme.surface)
        }
    }
}
