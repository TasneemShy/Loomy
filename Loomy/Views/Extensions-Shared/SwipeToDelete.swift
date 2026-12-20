//
//  SwipeToDelete.swift
//  Loomy
//

import SwiftUI

extension View {
    /// A red swipe button that asks before acting. `message` says what else is lost or kept; nil when nothing is.
    func swipeToDelete(
        _ label: LocalizedStringKey = "Delete",
        systemImage: String = "trash",
        question: LocalizedStringKey,
        confirm: LocalizedStringKey,
        message: @escaping () -> Text?,
        action: @escaping () -> Void
    ) -> some View {
        modifier(SwipeToDelete(label: label, systemImage: systemImage, question: question, confirm: confirm, message: message, action: action))
    }
}

/// Goes on the row itself, so the question points at what it is about.
private struct SwipeToDelete: ViewModifier {
    @Environment(\.theme) private var theme
    @State private var isAsking = false
    let label: LocalizedStringKey
    let systemImage: String
    let question: LocalizedStringKey
    let confirm: LocalizedStringKey
    let message: () -> Text?
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions {
                // No destructive role: it makes the row leave at once, taking the question with it.
                Button(label, systemImage: systemImage) { isAsking = true }
                    .tint(theme.danger)
            }
            .confirmationDialog(question, isPresented: $isAsking, titleVisibility: .visible) {
                Button(confirm, role: .destructive, action: action)
            } message: {
                message()
            }
    }
}
