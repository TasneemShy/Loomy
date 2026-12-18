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

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline)
                .foregroundStyle(theme.text)
            Spacer()
            Text(detail)
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
