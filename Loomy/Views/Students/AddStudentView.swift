//
//  AddStudentView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct AddStudentView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // MARK: - State Properties
    @State private var name = ""
    @State private var phoneNumber = ""
    @State private var parentName = ""
    @State private var parentPhoneNumber = ""
    @State private var saveError: String?

    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                Section("Basic Info") {
                    TextField("Student Name", text: $name)
                        .accessibilityLabel("Student Name")
                        .textInputAutocapitalization(.words)
                    TextField("Phone Number", text: $phoneNumber)
                        .accessibilityLabel("Phone Number")
                        .keyboardType(.phonePad)
                    }.listRowBackground(theme.surface)
                                
                Section("Parent Info (Optional)") {
                    TextField("Parent Name", text: $parentName)
                        .accessibilityLabel("Parent Name")
                    TextField("Parent Phone", text: $parentPhoneNumber)
                        .accessibilityLabel("Parent Phone")
                        .keyboardType(.phonePad)
                    }.listRowBackground(theme.surface)
            }
            .navigationTitle("New Student")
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
extension AddStudentView {
    
    /// أزرار التحكم في الشريط العلوي (حفظ وإلغاء)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
                saveStudent()
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                dismiss()
            }
        }
    }
}

// MARK: - Logic & Helpers
extension AddStudentView {
    
    /// إنشاء وحفظ الطالب الجديد في قاعدة البيانات
    private func saveStudent() {
        let newStudent = Student(
                    name: name,
                    phoneNumber: phoneNumber.isEmpty ? nil : phoneNumber,
                    parentName: parentName.isEmpty ? nil : parentName,
                    parentPhoneNumber: parentPhoneNumber.isEmpty ? nil : parentPhoneNumber
                )
        modelContext.insert(newStudent)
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
    AddStudentView()
        .modelContainer(for: Student.self, inMemory: true)
}
