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
    @State private var studentDetails: [PersistentIdentifier: (rate: String, paid: String)] = [:]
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
            .onAppear(perform: setupInitialData)
            .sheet(isPresented: $isShowingAddStudent) { AddStudentView() }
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
        Section("Session Details") {
            Picker("Subject", selection: $selectedSubject) {
                Text("Select Subject").tag(nil as Subject?)
                ForEach(subjects) { subject in
                    Text("\(subject.name) (\(subject.isUniversity ? "Uni" : "School"))")
                        .tag(subject as Subject?)
                }
            }
            .onChange(of: selectedSubject) { updateAllRates() }
            
            Toggle("Online Session", isOn: $isOnline)
                .onChange(of: isOnline) { updateAllRates() }
            
            DatePicker("Date", selection: $date, displayedComponents: .date)
            
            Stepper("Hours: \(hours, specifier: "%.1f")", value: $hours, in: 0.5...10, step: 0.5)
                .onChange(of: hours) { updateAllRates() }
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
            .onChange(of: allStudents) { updateAllRates() }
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
                                TextField("Rate", text: binding(for: student.id, type: .rate))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                
                                TextField("Paid", text: binding(for: student.id, type: .paid))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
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
            updateAllRates()
        }
    }
    
    private func toggleStudent(_ student: Student) {
        if selectedStudentIDs.contains(student.id) {
            selectedStudentIDs.remove(student.id)
        } else {
            selectedStudentIDs.insert(student.id)
        }
        updateAllRates()
    }

    private func updateAllRates() {
        guard let subject = selectedSubject else { return }
        
        for id in selectedStudentIDs {
            let totalExpectedRate = PricingCalculator.sessionPrice(
                for: subject.rates,
                isOnline: isOnline,
                studentCount: selectedStudentIDs.count,
                hours: hours
            )
            let currentPaid = studentDetails[id]?.paid ?? ""
            
            studentDetails[id] = (rate: Money.editingText(totalExpectedRate), paid: currentPaid)
        }
    }
    
    private enum DetailType { case rate, paid }
    
    private func binding(for id: PersistentIdentifier, type: DetailType) -> Binding<String> {
        Binding(
            get: {
                type == .rate ? (studentDetails[id]?.rate ?? "") : (studentDetails[id]?.paid ?? "")
            },
            set: { newValue in
                var current = studentDetails[id] ?? (rate: "", paid: "")
                if type == .rate { current.rate = newValue }
                else { current.paid = newValue }
                studentDetails[id] = current
            }
        )
    }

    private func saveSession() {
        guard let subject = selectedSubject else { return }
        let chosen = allStudents.filter { selectedStudentIDs.contains($0.id) }
        let standardPrice = PricingCalculator.sessionPrice(
            for: subject.rates, isOnline: isOnline, studentCount: chosen.count, hours: hours
        )

        // Check every amount before inserting anything.
        var amounts: [(student: Student, price: Decimal, paid: Decimal)] = []
        for student in chosen {
            let details = studentDetails[student.id] ?? (rate: "", paid: "")
            let price = details.rate.isEmpty ? standardPrice : Money.parse(details.rate)
            let paid = details.paid.isEmpty ? 0 : Money.parse(details.paid)
            guard let price, let paid, price >= 0, paid >= 0 else {
                saveError = String(localized: "Check the amounts for \(student.name): enter numbers, for example 62.5.")
                return
            }
            amounts.append((student, Money.rounded(price), paid))
        }

        let newSession = Session(date: date, hours: hours, isOnline: isOnline)
        newSession.subject = subject
        modelContext.insert(newSession)

        for (student, price, paid) in amounts {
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
