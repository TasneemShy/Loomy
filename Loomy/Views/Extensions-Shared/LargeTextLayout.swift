//
//  LargeTextLayout.swift
//  Loomy
//
//  Rows that go from side by side to one under the other at the accessibility text sizes,
//  where half a row is too narrow for a name or an amount. Other sizes look as with an HStack.
//

import SwiftUI

/// An HStack that stacks its content at the accessibility text sizes. Use `RowSpacer` inside it, not `Spacer`.
struct LargeTextStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var spacing: CGFloat?
    var alignment: VerticalAlignment = .center
    @ViewBuilder let content: Content

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: alignment, spacing: spacing) { content }
        }
    }
}

/// Pushes the two sides of a `LargeTextStack` row apart; nothing once the row is stacked.
struct RowSpacer: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if !dynamicTypeSize.isAccessibilitySize { Spacer() }
    }
}

extension View {
    /// Keeps an amount or a phone number in one piece at the accessibility text sizes: smaller rather than split or cut.
    func wholeAmount() -> some View {
        modifier(WholeAmount())
    }
}

private struct WholeAmount: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let isLarge = dynamicTypeSize.isAccessibilitySize
        content
            .lineLimit(isLarge ? 1 : nil)
            .minimumScaleFactor(isLarge ? 0.5 : 1)
    }
}
