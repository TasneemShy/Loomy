//
//  SubjectDetailView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct SubjectDetailView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    let subject: Subject
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(SaveErrorReporter.self) private var saveErrors
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils

    // MARK: - State Properties
    @State private var draft: SubjectDraft

    init(subject: Subject) {
        self.subject = subject
        _draft = State(initialValue: SubjectDraft(subject))
    }

    // MARK: - Main Body
    var body: some View {
        Form {
            summarySection
            SubjectFormSections(
                draft: $draft,
                explainsEmptyName: true,
                // Changing them re-prices the session (SessionPayments.repriceAttendances).
                priceNote: "Sessions already added keep their price, unless you change their hours or place."
            )
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Edit Subject")
        .navigationBarTitleDisplayMode(.inline)
        // Saved when leaving instead of trusting autosave (R3.4).
        .onDisappear(perform: saveChanges)
        .onAppear { if isGone { dismiss() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { saveChanges() }
        }
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension SubjectDetailView {
    /// What was taught so far.
    private var summarySection: some View {
        let summary = SubjectSummary(sessions: isGone ? [] : subject.sessions)
        let hours = summary.hours.formatted(.number.precision(.fractionLength(0...1)))
        let earned = summary.earned.formatted(currency: selectedCurrency)
        let sessions = summary.sessionCount == 1 ? "1 session" : "\(summary.sessionCount) sessions"
        return Section {
            VStack(alignment: .leading, spacing: 6) {
                let name = Text(draft.validName ?? subject.name).font(.title2.bold())
                let level = LevelBadge(isUniversity: draft.isUniversity)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { name; level }
                    VStack(alignment: .leading, spacing: 4) { name; level }
                }
                Text(summary.sessionCount == 0 ? "No sessions yet" : "\(sessions) · \(hours)h · \(earned) earned")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityLabel(summary.sessionCount == 0 ? "No sessions yet" : "\(sessions), \(hours) hours, \(earned) earned")
            }
            .accessibilityElement(children: .combine)
        }
        .listRowBackground(theme.surface)
    }
}

// MARK: - Logic & Helpers
extension SubjectDetailView {
    /// True once the data was cleared or restored from the Settings tab while this page was open.
    private var isGone: Bool {
        subject.modelContext == nil || subject.isDeleted
    }

    private func saveChanges() {
        guard !isGone else { return }
        draft.apply(to: subject)
        saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the subject."))
    }
}
