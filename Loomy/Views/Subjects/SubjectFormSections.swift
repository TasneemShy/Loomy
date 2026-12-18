//
//  SubjectFormSections.swift
//  Loomy
//
//  The fields shared by New Subject and Edit Subject: name, level and the price table.
//

import SwiftUI

struct SubjectFormSections: View {
    @Binding var draft: SubjectDraft
    /// Edit Subject says why an emptied name isn't saved; New Subject only keeps Save off.
    var explainsEmptyName = false
    var priceNote: LocalizedStringKey?

    @Environment(\.theme) private var theme

    var body: some View {
        Section {
            TextField("Name", text: $draft.name, prompt: Text("e.g. Calculus"))
                .textInputAutocapitalization(.words)
                .accessibilityLabel("Name")
        } header: {
            Text("Name")
        } footer: {
            if explainsEmptyName, draft.validName == nil {
                FormProblem("A subject needs a name.")
            }
        }
        .listRowBackground(theme.surface)

        Section("Level") {
            Picker("Level", selection: $draft.isUniversity) {
                Text("University").tag(true)
                Text("School").tag(false)
            }
            .pickerStyle(.segmented)
        }
        .listRowBackground(theme.surface)

        Section {
            SubjectPriceTable(draft: $draft)
        } header: {
            Text("Price per hour")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if !draft.hasValidRates() {
                    FormProblem("Enter prices as numbers, for example \(Money.editingText(82.5)).")
                }
                if let priceNote {
                    Text(priceNote)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .listRowBackground(theme.surface)
    }
}

/// Why something typed can't be saved, under its section.
private struct FormProblem: View {
    @Environment(\.theme) private var theme
    private let message: LocalizedStringKey

    init(_ message: LocalizedStringKey) {
        self.message = message
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .accessibilityHidden(true)
            Text(message)
        }
        .foregroundStyle(theme.danger)
    }
}

// MARK: - Price table

/// Solo and group prices, in person and online. Where two columns of amounts don't fit
/// (large text, small iPhones) the two places are stacked.
private struct SubjectPriceTable: View {
    @Binding var draft: SubjectDraft
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            grid
            stack
        }
        .padding(.vertical, 6)
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 10) {
            GridRow {
                // Sized like the rows below, or the grid leaves a gap after the last column.
                GroupLabel(isGroup: true)
                    .hidden()
                PlaceLabel(isOnline: false)
                    .frame(maxWidth: .infinity, alignment: .leading)
                PlaceLabel(isOnline: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach([false, true], id: \.self) { isGroup in
                GridRow {
                    GroupLabel(isGroup: isGroup)
                    field(isGroup: isGroup, isOnline: false)
                    field(isGroup: isGroup, isOnline: true)
                }
            }
        }
    }

    private var stack: some View {
        // At accessibility sizes the amount needs the full width too.
        let row = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 10) {
            ForEach([false, true], id: \.self) { isOnline in
                PlaceLabel(isOnline: isOnline)
                    .padding(.top, isOnline ? 12 : 0)
                ForEach([false, true], id: \.self) { isGroup in
                    row {
                        // As wide as the longer label, so the fields line up.
                        GroupLabel(isGroup: true)
                            .hidden()
                            .overlay(alignment: .leading) { GroupLabel(isGroup: isGroup) }
                        field(isGroup: isGroup, isOnline: isOnline)
                    }
                }
            }
        }
    }

    private func field(isGroup: Bool, isOnline: Bool) -> PriceField {
        switch (isGroup, isOnline) {
        case (false, false): PriceField(text: $draft.offlineSolo, label: "Solo, in person, per hour")
        case (false, true): PriceField(text: $draft.onlineSolo, label: "Solo, online, per hour")
        case (true, false): PriceField(text: $draft.offlineGroup, label: "Group, in person, per hour")
        case (true, true): PriceField(text: $draft.onlineGroup, label: "Group, online, per hour")
        }
    }
}

/// Column title. Hidden from VoiceOver: each field says its own place and size.
private struct PlaceLabel: View {
    @Environment(\.theme) private var theme
    let isOnline: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: isOnline ? "globe" : "house.fill")
            Text(isOnline ? "Online" : "In person")
        }
        .font(.subheadline.weight(.semibold))
        .fixedSize()
        .foregroundStyle(isOnline ? theme.online : theme.inPerson)
        .accessibilityHidden(true)
    }
}

/// Row title, hidden from VoiceOver like `PlaceLabel`.
private struct GroupLabel: View {
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .subheadline) private var iconWidth: CGFloat = 24
    let isGroup: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isGroup ? "person.2.fill" : "person.fill")
                .foregroundStyle(theme.secondaryText)
                .frame(width: iconWidth)
            Text(isGroup ? "Group" : "Solo")
                .fixedSize()
        }
        .font(.subheadline)
        .accessibilityHidden(true)
    }
}

private struct PriceField: View {
    @Binding var text: String
    let label: LocalizedStringKey

    @Environment(\.theme) private var theme
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @FocusState private var isFocused: Bool
    /// Room for the symbol and an amount like 100.50.
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 92

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        HStack(spacing: 4) {
            Text(selectedCurrency.rawValue)
                .foregroundStyle(theme.secondaryText)
                .accessibilityHidden(true)
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .fontWeight(.semibold)
                .focused($isFocused)
                .accessibilityLabel(label)
        }
        .padding(.horizontal, 10)
        .frame(minWidth: width, idealWidth: width, maxWidth: .infinity, minHeight: 44)
        .background(theme.background, in: shape)
        .overlay {
            if SubjectDraft.rate(text) == nil {
                shape.strokeBorder(theme.danger, lineWidth: 1.5)
            }
        }
        .contentShape(shape)
        .onTapGesture { isFocused = true }
    }
}
