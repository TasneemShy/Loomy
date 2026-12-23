//
//  ShowAllButton.swift
//  Loomy
//

import SwiftUI

/// The last row of a shortened list: shows the rest, then goes back to the short list.
struct ShowAllButton: View {
    @Environment(\.theme) private var theme
    @Binding var isOn: Bool
    let count: Int
    let spoken: LocalizedStringKey

    var body: some View {
        Button {
            withAnimation { isOn.toggle() }
        } label: {
            Text(isOn ? "Show Less" : "Show All (\(count))")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.accent)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(isOn ? Text("Show Less") : Text(spoken))
    }
}
