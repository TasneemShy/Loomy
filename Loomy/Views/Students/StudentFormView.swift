//
//  StudentFormView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

/// New Student, and Edit Student when given one.
struct StudentFormView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var students: [Student]
    @Query(sort: \Subject.name) private var subjects: [Subject]
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils

    private let student: Student?
    /// Called with the new student once they are saved.
    private let onAdd: (Student) -> Void

    // MARK: - State Properties
    @State private var draft: StudentDraft
    @State private var savedDraft: StudentDraft
    @State private var showsParent: Bool
    @State private var contactPerson: Person?
    @State private var sameNameStudent: String?
    @State private var saveError: String?
    @FocusState private var focus: Field?

    private enum Person { case student, parent }
    private enum Field { case name, parentName }

    init(student: Student? = nil, onAdd: @escaping (Student) -> Void = { _ in }) {
        self.student = student
        self.onAdd = onAdd
        let draft = student.map { StudentDraft($0) } ?? StudentDraft()
        _draft = State(initialValue: draft)
        _savedDraft = State(initialValue: draft)
        _showsParent = State(initialValue: draft.hasParent)
    }

    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                studentSection
                lessonsSection
                parentSection
                if student == nil { notesSection }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(student == nil ? "New Student" : "Edit Student")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .interactiveDismissDisabled(draft != savedDraft)
            .onAppear { if student == nil { focus = .name } }
            .contactPicker(isPresented: Binding(get: { contactPerson != nil }, set: { if !$0 { contactPerson = nil } }), onPick: fill)
            .alert("Same name", isPresented: Binding(get: { sameNameStudent != nil }, set: { if !$0 { sameNameStudent = nil } }),
                   presenting: sameNameStudent) { _ in
                Button(student == nil ? "Add Anyway" : "Save Anyway") { save() }
                Button("Cancel", role: .cancel) {}
            } message: { name in
                Text("You already have a student called \(name).")
            }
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
extension StudentFormView {
    private var studentSection: some View {
        Section {
            TextField("Name", text: $draft.name)
                .accessibilityLabel("Student Name")
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .focused($focus, equals: .name)
            TextField("Phone", text: $draft.phone)
                .accessibilityLabel("Phone Number")
                .keyboardType(.phonePad)
                .wholeAmount()
            contactsButton(for: .student)
                .accessibilityHint("Fills in the student's name and phone")
        }
        .listRowBackground(theme.surface)
    }

    /// What New Session fills in for this student.
    private var lessonsSection: some View {
        Section {
            if !subjects.isEmpty {
                Picker("Usual Subject", selection: $draft.usualSubject) {
                    Text("None").tag(nil as Subject?)
                    ForEach(subjects) { subject in
                        Text("\(subject.name) (\(subject.isUniversity ? "Uni" : "School"))").tag(subject as Subject?)
                    }
                }
            }
            LargeTextStack {
                Text("Price per Hour (\(selectedCurrency.symbol))")
                    .accessibilityHidden(true)
                RowSpacer()
                TextField("Same as subject", text: $draft.pricePerHour)
                    .amountKeyboard()
                    .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                    .accessibilityLabel("Price per hour")
            }
        } header: {
            Text("Lessons")
        } footer: {
            if !draft.hasValidPrice() {
                FormProblem("Enter the price as a number, for example \(Money.editingText(82.5)).")
            } else if !draft.pricePerHour.isEmpty {
                Text("For one-to-one lessons. In a group, the subject's group price is used.")
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .listRowBackground(theme.surface)
    }

    private var parentSection: some View {
        Section {
            if showsParent {
                TextField("Parent Name", text: $draft.parentName)
                    .accessibilityLabel("Parent Name")
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focus, equals: .parentName)
                TextField("Parent Phone", text: $draft.parentPhone)
                    .accessibilityLabel("Parent Phone")
                    .keyboardType(.phonePad)
                    .wholeAmount()
                contactsButton(for: .parent)
                    .accessibilityHint("Fills in the parent's name and phone")
            } else {
                Button {
                    withAnimation { showsParent = true }
                    focus = .parentName
                } label: {
                    Label("Add Parent", systemImage: "plus")
                        .foregroundStyle(theme.accent)
                }
            }
        }
        .listRowBackground(theme.surface)
    }

    private var notesSection: some View {
        Section {
            TextField("Notes", text: $draft.notes, axis: .vertical)
                .accessibilityLabel("Notes")
                .lineLimit(2...)
        }
        .listRowBackground(theme.surface)
    }

    private func contactsButton(for person: Person) -> some View {
        Button {
            focus = nil
            contactPerson = person
        } label: {
            Label("Choose from Contacts", systemImage: "person.crop.circle")
                .foregroundStyle(theme.accent)
        }
    }

    /// أزرار التحكم في الشريط العلوي (حفظ وإلغاء)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            SaveButton { checkNameAndSave() }
                .disabled(draft.validName == nil || !draft.hasValidPrice())
        }
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
    }
}

// MARK: - Logic & Helpers
extension StudentFormView {
    private func fill(_ contact: PickedContact) {
        switch contactPerson {
        case .student:
            if !contact.name.isEmpty { draft.name = contact.name }
            if !contact.phone.isEmpty { draft.phone = contact.phone }
        case .parent:
            if !contact.name.isEmpty { draft.parentName = contact.name }
            if !contact.phone.isEmpty { draft.parentPhone = contact.phone }
        case nil:
            break
        }
    }

    private func checkNameAndSave() {
        if let other = draft.sameName(in: students, editing: student) {
            sameNameStudent = other.name
        } else {
            save()
        }
    }

    private func save() {
        let added = student == nil ? draft.makeStudent() : nil
        if let added { modelContext.insert(added) }
        if let student { draft.applyDetails(to: student) }
        do {
            try Persistence.saveAction(modelContext)
            if let added { onAdd(added) }
            dismiss()
        } catch {
            saveError = Persistence.formFailureMessage
        }
    }
}

// MARK: - Preview
#Preview {
    StudentFormView()
        .modelContainer(for: Student.self, inMemory: true)
}
