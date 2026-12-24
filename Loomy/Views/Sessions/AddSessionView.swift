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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    @Query(sort: \Subject.name) private var subjects: [Subject]
    @Query(sort: \Student.name) private var allStudents: [Student]
    @Query(sort: \Session.date, order: .reverse) private var sessions: [Session]
    
    var initialDate: Date = Date()
    
    // MARK: - State Properties
    @State private var selectedSubject: Subject?
    /// The usual subject filled in for the tutor, until they pick one themselves.
    @State private var suggestedSubject: Subject?
    
    @State private var date: Date
    
    @State private var hours = 1.0
    @State private var isOnline = false
    
    @State private var isShowingAddStudent = false
    @State private var selectedStudentIDs = Set<PersistentIdentifier>()
    @State private var amounts: [PersistentIdentifier: SessionAmountsDraft] = [:]
    @State private var search = ""
    @FocusState private var isSearching: Bool
    private static let searchRow = "search"
    @State private var showsAllStudents = false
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
            ScrollViewReader { page in
                Form {
                    repeatSection
                    sessionDetailsSection
                    studentSelectionSection
                    pricingSection
                }
                // On a small iPhone the keyboard would cover the names that were found.
                .onChange(of: isSearching) { if isSearching { showSearch(in: page) } }
                .onChange(of: search) { if isSearching { showSearch(in: page) } }
            }
            .navigationTitle("New Session")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: setupInitialData)
            .onChange(of: chosenStudents.map(\.id)) { suggestSubject() }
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
    
    /// Fills the form from an earlier session. The date stays, and what was paid is not copied.
    @ViewBuilder
    private var repeatSection: some View {
        let earlier = SessionRepeats.recent(sessions, with: preSelectedStudent)
        if !earlier.isEmpty {
            Section {
                Menu {
                    ForEach(earlier) { session in
                        let title = "\(session.subject?.name ?? Subject.missingName) · \(session.hours.formatted(.number.precision(.fractionLength(0...1))))h"
                        let names = session.attendanceRecords.compactMap { $0.student?.name }.sorted().joined(separator: ", ")
                        Button { fill(from: session) } label: {
                            Text(title)
                            Text(names)
                            Image(systemName: session.isOnline ? "globe" : "house.fill")
                        }
                        // The menu would speak only the title, which two lessons can share.
                        .accessibilityLabel("\(title), \(names), \(session.isOnline ? "Online" : "In person")")
                    }
                } label: {
                    Group {
                        // A menu cuts its label at two lines: at the largest text sizes only the words fit.
                        if dynamicTypeSize.isAccessibilitySize {
                            Text("Repeat a Session").multilineTextAlignment(.leading)
                        } else {
                            Label("Repeat a Session", systemImage: "arrow.clockwise")
                        }
                    }
                    .foregroundStyle(theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
            }.listRowBackground(theme.surface)
        }
    }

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
            let isShortened = allStudents.count > StudentChoices.shortListCount
            let shown = StudentChoices.shown(
                StudentChoices.recentFirst(allStudents), chosen: selectedStudentIDs, search: search, showsAll: showsAllStudents
            )
            if isShortened {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                    TextField("Search", text: $search)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($isSearching)
                        .accessibilityLabel("Search students")
                }
                .id(Self.searchRow)
            }
            ForEach(shown) { student in
                StudentChoiceRow(name: student.name, isSelected: selectedStudentIDs.contains(student.id)) {
                    toggleStudent(student)
                }
            }
            if !search.isEmpty {
                if shown.isEmpty {
                    Text("No students found")
                        .foregroundStyle(theme.secondaryText)
                }
            } else if showsAllStudents || shown.count < allStudents.count {
                ShowAllButton(isOn: $showsAllStudents, count: allStudents.count, spoken: "Show all \(allStudents.count) students")
            }
        } header: {
            LargeTextStack {
                Text("Select Students")
                RowSpacer()
                Button(action: { isShowingAddStudent = true }) {
                    Label("Quick Add", systemImage: "person.badge.plus")
                        .font(.caption).bold()
                }
            }
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثالث: تفاصيل السعر والدفع لكل طالب مختار
    @ViewBuilder
    private var pricingSection: some View {
        if !selectedStudentIDs.isEmpty {
            Section {
                ForEach(chosenStudents) { student in
                    let standardPrice = standardPrice(for: student)
                    VStack(alignment: .leading, spacing: 8) {
                        LargeTextStack {
                            Text(student.name).font(.subheadline).bold()
                            RowSpacer()
                            paidInFullButton(for: student)
                        }
                        HStack {
                            // Cleared, it shows the standard price that will be used.
                            TextField(standardPrice.map { Money.editingText($0) } ?? String(localized: "Price"),
                                      text: priceText(for: student))
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Price for \(student.name)")
                            
                            TextField("Paid", text: paidText(for: student))
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityLabel("Paid by \(student.name)")
                        }
                    }
                    .padding(.vertical, 2)
                    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
            } header: {
                LargeTextStack {
                    Text("Pricing per Student")
                    RowSpacer()
                    if selectedStudentIDs.count > 1 {
                        Button("All Paid in Full") {
                            for id in selectedStudentIDs { amounts[id, default: SessionAmountsDraft()].setPaidInFull(true) }
                        }
                        .font(.caption).bold()
                    }
                }
            }.listRowBackground(theme.surface)
        }
    }

    private func paidInFullButton(for student: Student) -> some View {
        let isOn = amounts[student.id]?.isPaidInFull ?? false
        return Button {
            amounts[student.id, default: SessionAmountsDraft()].setPaidInFull(!isOn)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                Text("Paid in Full")
            }
            .font(.caption.bold())
            .foregroundStyle(theme.accent)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        // Without a style of its own, a tap anywhere on the row would press it.
        .buttonStyle(.borderless)
        .accessibilityLabel("\(student.name) paid in full")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
    
    /// أزرار التحكم في الشريط العلوي
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            SaveButton { saveSession() }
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
    
    private var chosenStudents: [Student] {
        allStudents.filter { selectedStudentIDs.contains($0.id) }
    }

    private func showSearch(in page: ScrollViewProxy) {
        withAnimation { page.scrollTo(Self.searchRow, anchor: .top) }
    }

    private func fill(from session: Session) {
        selectedSubject = session.subject
        suggestedSubject = nil
        hours = session.hours
        isOnline = session.isOnline
        amounts = SessionRepeats.amounts(repeating: session)
        selectedStudentIDs = Set(amounts.keys)
        search = ""
    }
    
    private func toggleStudent(_ student: Student) {
        if selectedStudentIDs.contains(student.id) {
            selectedStudentIDs.remove(student.id)
        } else {
            selectedStudentIDs.insert(student.id)
            // Found and chosen: back to the list, where the student now shows, ready for the next name.
            search = ""
        }
    }

    private func suggestSubject() {
        let subject = UsualSubject.subject(current: selectedSubject, suggested: suggestedSubject, students: chosenStudents)
        guard subject !== selectedSubject else { return }
        selectedSubject = subject
        suggestedSubject = subject
    }

    /// What this student is charged by their own price or the subject's rates, for the choices made so far.
    private func standardPrice(for student: Student) -> Decimal? {
        guard let subject = selectedSubject else { return nil }
        return PricingCalculator.sessionPrice(
            for: subject.rates, isOnline: isOnline, studentCount: selectedStudentIDs.count, hours: hours,
            ownPricePerHour: student.pricePerHour
        )
    }

    private func priceText(for student: Student) -> Binding<String> {
        Binding {
            (amounts[student.id] ?? SessionAmountsDraft()).priceText(standard: standardPrice(for: student))
        } set: {
            amounts[student.id, default: SessionAmountsDraft()].editPrice($0, standard: standardPrice(for: student))
        }
    }

    private func paidText(for student: Student) -> Binding<String> {
        Binding {
            amounts[student.id]?.paidText(standard: standardPrice(for: student)) ?? ""
        } set: {
            amounts[student.id, default: SessionAmountsDraft()].editPaid($0, standard: standardPrice(for: student))
        }
    }

    private func saveSession() {
        guard let subject = selectedSubject else { return }

        // Check every amount before inserting anything.
        var checked: [(student: Student, price: Decimal, isCustom: Bool, paid: Decimal)] = []
        for student in chosenStudents {
            guard let standardPrice = standardPrice(for: student) else { return }
            let draft = amounts[student.id] ?? SessionAmountsDraft()
            guard let price = draft.price(standard: standardPrice), let paid = draft.paidAmount(standard: standardPrice) else {
                saveError = String(localized: "Check the amounts for \(student.name): enter numbers, for example 62.5.")
                return
            }
            checked.append((student, price, price != standardPrice, paid))
        }

        let newSession = Session(date: date, hours: hours, isOnline: isOnline)
        newSession.subject = subject
        modelContext.insert(newSession)

        for (student, price, isCustom, paid) in checked {
            let attendance = Attendance(student: student, session: newSession, agreedAmount: price, isCustomPrice: isCustom)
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
