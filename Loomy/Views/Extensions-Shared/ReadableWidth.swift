//
//  ReadableWidth.swift
//  Loomy
//
//  Keeps lists, forms and the dashboard at a comfortable width on iPad and in iPhone landscape,
//  centred, instead of stretching rows and cards across the whole screen.
//

import SwiftUI

extension View {
    /// Centres the scrolling content of a List, Form or ScrollView in a column at most `maxWidth` wide.
    /// Narrower screens, such as an iPhone in portrait, are left exactly as they are.
    func readableWidth(_ maxWidth: CGFloat = ReadableWidth.standard) -> some View {
        modifier(ReadableWidth(maxWidth: maxWidth))
    }
}

struct ReadableWidth: ViewModifier {
    /// Wide enough for two dashboard cards side by side, narrow enough that a row can be read at a glance.
    static let standard: CGFloat = 720
    /// The Sessions screen, sized to the month calendar at its top.
    static let calendar: CGFloat = 560

    let maxWidth: CGFloat
    @State private var margin: CGFloat = 0

    func body(content: Content) -> some View {
        content
            // Padding the safe area, not the content margins: a List measures content margins from its own edges,
            // so with the iPad sidebar open its rows would slide under the sidebar. Lists, Forms and ScrollViews all
            // keep their rows inside the safe area, and the background still fills the screen.
            // An empty edge set adds nothing, so the view keeps its identity and scroll position when the width changes.
            .safeAreaPadding(margin > 0 ? .horizontal : [], margin)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                margin = ReadableWidth.margin(forWidth: width, maxWidth: maxWidth)
            }
    }

    /// The extra space on each side that brings the content down to `maxWidth`; 0 when it already fits.
    static func margin(forWidth width: CGFloat, maxWidth: CGFloat) -> CGFloat {
        guard width.isFinite, width > maxWidth else { return 0 }
        return ((width - maxWidth) / 2).rounded(.down)
    }
}
