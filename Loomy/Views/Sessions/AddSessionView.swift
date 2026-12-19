//
//  AddSessionView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct AddSessionView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \Subject.name) private var subjects: [Subject]
    @Query(sort: \Student.name) private var allStudents: [Student]
    
    var initialDate: Date = Date()
    
    // MARK: - State Properties
    @State private var selectedSubject: Subject?
    
    @State private var date: Date
    
    @State private var hours = 1.0
    @State private var isOnline = false
    
    @State private var isShowingAddStudent = false
    @State private var selectedStudentIDs = Set<PersistentIdentifier>()
    @State private var amounts: [PersistentIdentifier: SessionAmountsDraft] = [:]
    @State private var saveError: String?
    
    var preSelectedStudent: Student? = nil

    // في ملف AddSessionView.swift
    init(initialDate: Date = Date(), preSelectedStudent: Student? = nil) {
        _date = State(initialValue: initialDate)
        self.preSelectedStudent = preSelectedStudent
    }
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                sessionDetailsSection
                studentSelectionSection
                pricingSection
            }
            .navigationTitle("New Session")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: setupInitialData)
            .sheet(isPresented: $isShowingAddStudent) {
                StudentFormView { selectedStudentIDs.insert($0.id) }
            }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .toolbar { toolbarContent }
            .applyLoomyTheme()
        }
    }
}

// MARK: - Subviews
extension AddSessionView {
    
    /// القسم الأول: تفاصيل الحصة (المادة، النوع، التاريخ، الساعات)
    private var sessionDetailsSection: some View {
        Section {
            Picker("Subject", selection: $selectedSubject) {
                Text("Select Subject").tag(nil as Subject?)
                ForEach(subjects) { subject in
                    Text("\(subject.name) (\(subject.isUniversity ? "Uni" : "School"))")
                        .tag(subject as Subject?)
                }
            }
            
            Toggle("Online Session", isOn: $isOnline)
            
            DatePicker("Date", selection: $date, displayedComponents: .date)
            
            Stepper("Duration: \(hours.formatted(.number.precision(.fractionLength(0...1))))h",
                    value: $hours, in: 0.5...10, step: 0.5)
        } header: {
            Text("Session Details")
        } footer: {
            if subjects.isEmpty {
                Text("Add a subject first, in the Subjects tab.")
            }
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثاني: اختيار الطلاب مع زر الإضافة السريعة
    private var studentSelectionSection: some View {
        Section {
            List(allStudents) { student in
                // A real button, so VoiceOver reads it as one and says whether the student is selected.
                Button { toggleStudent(student) } label: {
                    HStack {
                        Text(student.name)
                        Spacer()
                        if selectedStudentIDs.contains(student.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(theme.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .tint(theme.text)
                .accessibilityAddTraits(selectedStudentIDs.contains(student.id) ? .isSelected : [])
            }
        } header: {
            HStack {
                Text("Select Students")
                Spacer()
                Button(action: { isShowingAddStudent = true }) {
                    Label("Quick Add", systemImage: "person.badge.plus")
                        .font(.caption).bold()
                }
            }
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثالث: تفاصيل السعر والدفع لكل طالب مختار
    private var pricingSection: some View {
        Group {
            if !selectedStudentIDs.isEmpty {
                Section("Pricing per Student") {
                    ForEach(allStudents.filter { selectedStudentIDs.contains($0.id) }) { student in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(student.name).font(.subheadline).bold()
                            HStack {
                                // Cleared, it shows the standard price that will be used.
                                TextField(standardPrice.map { Money.editingText($0) } ?? String(localized: "Price"),
                                          text: priceText(for: student.id))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .accessibilityLabel("Price for \(student.name)")
                                
                                TextField("Paid", text: paidText(for: student.id))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                    .accessibilityLabel("Paid by \(student.name)")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }.listRowBackground(theme.surface)
            }
        }
    }
    
    /// أزرار التحكم في الشريط العلوي
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") { saveSession() }
                .disabled(selectedSubject == nil || selectedStudentIDs.isEmpty)
        }
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
    }
}

// MARK: - Logic & Helpers
extension AddSessionView {
    
    private func setupInitialData() {
        if let student = preSelectedStudent {
            selectedStudentIDs.insert(student.id)
        }
    }
    
    private func toggleStudent(_ student: Student) {
        if selectedStudentIDs.contains(student.id) {
            selectedStudentIDs.remove(student.id)
        } else {
            selectedStudentIDs.insert(student.id)
        }
    }

    /// What one student is charged by the subject's rates, for the choices made so far.
    private var standardPrice: Decimal? {
        guard let subject = selectedSubject else { return nil }
        return PricingCalculator.sessionPrice(
            for: subject.rates, isOnline: isOnline, studentCount: selectedStudentIDs.count, hours: hours
        )
    }

    private func priceText(for id: PersistentIdentifier) -> Binding<String> {
        Binding {
            (amounts[id] ?? SessionAmountsDraft()).priceText(standard: standardPrice)
        } set: {
            amounts[id, default: SessionAmountsDraft()].editPrice($0, standard: standardPrice)
        }
    }

    private func paidText(for id: PersistentIdentifier) -> Binding<String> {
        Binding { amounts[id]?.paid ?? "" } set: { amounts[id, default: SessionAmountsDraft()].paid = $0 }
    }

    private func saveSession() {
        guard let subject = selectedSubject, let standardPrice else { return }

        // Check every amount before inserting anything.
        var checked: [(student: Student, price: Decimal, paid: Decimal)] = []
        for student in allStudents where selectedStudentIDs.contains(student.id) {
            let draft = amounts[student.id] ?? SessionAmountsDraft()
            guard let price = draft.price(standard: standardPrice), let paid = draft.paidAmount() else {
                saveError = String(localized: "Check the amounts for \(student.name): enter numbers, for example 62.5.")
                return
            }
            checked.append((student, price, paid))
        }

        let newSession = Session(date: date, hours: hours, isOnline: isOnline)
        newSession.subject = subject
        modelContext.insert(newSession)

        for (student, price, paid) in checked {
            let attendance = Attendance(student: student, session: newSession, agreedAmount: price, isCustomPrice: price != standardPrice)
            modelContext.insert(attendance)
            SessionPayments.setRecordedAmount(paid, for: attendance, in: modelContext)
        }

        do {
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch {
            saveError = Persistence.formFailureMessage
        }
    }
}
