//
//  AddStudentsView.swift
//  Loomy
//

import SwiftUI
import SwiftData

/// Picks students to add to a saved session.
struct AddStudentsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Student.name) private var allStudents: [Student]

    let session: Session

    @State private var chosen = Set<PersistentIdentifier>()
    @State private var search = ""
    @State private var saveError: String?

    var body: some View {
        let available = SessionChanges.studentsToAdd(to: session, from: allStudents)
        let shown = StudentRows.rows(of: available, matching: search, sortedBy: .name)
        NavigationStack {
            List(shown) { student in
                StudentChoiceRow(name: student.name, isSelected: chosen.contains(student.id)) {
                    chosen.formSymmetricDifference([student.id])
                }
                .listRowBackground(theme.surface)
            }
            .overlay {
                if available.isEmpty {
                    ContentUnavailableView("No other students", systemImage: "person.2")
                } else if shown.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
            .searchable(text: $search, prompt: "Search")
            .navigationTitle("Add Students")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    SaveButton { save(available.filter { chosen.contains($0.id) }) }
                        .disabled(chosen.isEmpty)
                }
            }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .applyLoomyTheme()
        }
        .closesWhenGone(session)
    }

    private func save(_ students: [Student]) {
        SessionChanges.add(students, to: session, in: modelContext)
        do {
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch {
            saveError = Persistence.formFailureMessage
        }
    }
}

/// A student to tick. A real button, so VoiceOver reads it as one and says whether the student is selected.
struct StudentChoiceRow: View {
    @Environment(\.theme) private var theme
    let name: String
    let isSelected: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack {
                Text(name)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(theme.accent)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .tint(theme.text)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
