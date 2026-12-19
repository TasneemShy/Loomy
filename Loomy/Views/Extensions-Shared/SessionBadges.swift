//
//  SessionBadges.swift
//  Loomy
//
//  The small capsules on session, student and subject rows. One place, so every screen matches.
//

import SwiftUI

extension Subject {
    /// Stands in for the name once a session's subject was deleted.
    nonisolated static var missingName: String { String(localized: "No subject") }
}

/// University or school.
struct LevelBadge: View {
    @Environment(\.theme) private var theme
    let isUniversity: Bool

    var body: some View {
        Text(isUniversity ? "Uni" : "School")
            .badgeStyle(isUniversity ? theme.university : theme.school, theme: theme)
    }
}

/// Where a session takes place.
struct PlaceBadge: View {
    @Environment(\.theme) private var theme
    let isOnline: Bool

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isOnline ? "globe" : "house.fill")
            Text(isOnline ? "Online" : "In person")
        }
        .badgeStyle(isOnline ? theme.online : theme.inPerson, theme: theme)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isOnline ? "Online" : "In person")
    }
}

/// How many students attended. Grey: the icon and number already say it.
struct GroupSizeBadge: View {
    @Environment(\.theme) private var theme
    let count: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: count > 1 ? "person.2.fill" : "person.fill")
            Text(max(count, 1), format: .number)
        }
        .badgeStyle(theme.secondaryText, theme: theme)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count > 1 ? "\(count) students" : "1 student")
    }
}

private extension View {
    func badgeStyle(_ color: Color, theme: ThemeTokens) -> some View {
        font(.caption2.bold()) // scales with Dynamic Type
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(color)
            .background(theme.badgeFill(color), in: Capsule())
    }
}
