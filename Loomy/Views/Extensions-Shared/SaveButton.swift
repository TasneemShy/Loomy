//
//  SaveButton.swift
//  Loomy
//

import SwiftUI

/// The Save button of a form. The app-wide text color would hide that it is off, so it dims itself.
struct SaveButton: View {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let action: () -> Void

    var body: some View {
        Button("Save", action: action)
            .foregroundStyle(isEnabled ? theme.text : theme.secondaryText.opacity(0.5))
    }
}
