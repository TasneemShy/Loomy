//
//  DashboardSectionTitle.swift
//  Loomy
//

import SwiftUI

extension DashboardPeriod {
    var title: LocalizedStringKey {
        switch self {
        case .month: "This month"
        case .year: "This year"
        case .all: "All time"
        }
    }
}

/// A section's name and the time its numbers cover.
struct DashboardSectionTitle: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    /// The average amount, shown after the detail.
    var average: String?

    var body: some View {
        LargeTextStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.text)
            RowSpacer()
            Group {
                if let average {
                    Text("\(Text(detail)) · Avg \(average)")
                        .accessibilityLabel(Text("\(Text(detail)), average \(average)"))
                } else {
                    Text(detail)
                }
            }
            .font(.caption)
            .foregroundStyle(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
