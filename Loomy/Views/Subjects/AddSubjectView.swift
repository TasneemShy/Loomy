//
//  AddSubjectView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct AddSubjectView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    // MARK: - State Properties
    @State private var saveError: String?
    @State private var draft = SubjectDraft()

    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                SubjectFormSections(draft: $draft)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("New Subject")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .applyLoomyTheme()
        }
    }
}

// MARK: - Subviews
extension AddSubjectView {
    
    /// محتوى الـ Toolbar
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            SaveButton { saveSubject() }
                .disabled(draft.validName == nil || !draft.hasValidRates())
        }
        
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
    }
}

// MARK: - Logic & Helpers
extension AddSubjectView {
    
    /// تحويل البيانات وحفظ المادة الجديدة
    private func saveSubject() {
        guard let newSubject = draft.makeSubject() else { return }
        modelContext.insert(newSubject)
        do {
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch {
            saveError = Persistence.formFailureMessage
        }
    }
}

// MARK: - Preview
#Preview {
    AddSubjectView()
}
