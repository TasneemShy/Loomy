//
//  StudentListView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct StudentListView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Query(sort: \Student.name) private var students: [Student]
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    // MARK: - State Properties
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @State private var searchText = ""
    @State private var isShowingAddSheet = false
    @State private var sortOption: SortOption = .name
    /// The student shown on the right on iPad; on iPhone, the page that is open.
    @State private var selectedID: PersistentIdentifier?

    // MARK: - Computed Properties
    /// منطق الفلترة والترتيب المدمج
    var filteredAndSortedStudents: [Student] {
        StudentRows.rows(of: students, matching: searchText, sortedBy: sortOption)
    }
    
    var groupedStudents: [(key: Character, value: [Student])] {
        StudentRows.sections(of: filteredAndSortedStudents)
    }

    // MARK: - Main Body
    /// Looked up in the query, so a deleted student leaves the right side empty instead of showing stale data.
    private var selectedStudent: Student? {
        selectedID.flatMap { id in students.first { $0.persistentModelID == id } }
    }

    var body: some View {
        // iPad: list on the left, the chosen student on the right. iPhone and narrow windows: one column, as before.
        NavigationSplitView {
            List(selection: $selectedID) {
                if sortOption == .name && searchText.isEmpty {
                    // الحالة 1: تقسيم أبجدي (فقط عند الترتيب بالاسم وبدون بحث)
                    ForEach(groupedStudents, id: \.key) { section in
                        Section(header: Text(String(section.key))) {
                            ForEach(section.value) { student in
                                studentLink(for: student)
                            }
                        }
                    }
                } else {
                    ForEach(filteredAndSortedStudents) { student in
                        studentLink(for: student)
                    }
                }
            }
            // The left column would otherwise use the plain sidebar look, without the rounded rows.
            .listStyle(.insetGrouped)
            .startsAtTop(in: .students)
            .navigationTitle("Students")
            .readableWidth()
            // Larger text doesn't fit next to the buttons in the narrow iPad column, so the title goes below them.
            .toolbarTitleDisplayMode(horizontalSizeClass == .regular && dynamicTypeSize > .large ? .large : .inlineLarge)
            .searchable(text: $searchText, prompt: "Search for a student...")
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { StudentFormView() }
            .overlay { emptyStateView }
            .applyLoomyTheme()
            .navigationSplitViewColumnWidth(min: 320, ideal: 360, max: 420)
            // The split view's own background is plain white or black; it shows behind the iPad sidebar.
            .containerBackground(theme.background, for: .navigationSplitView)
        } detail: {
            if let student = selectedStudent {
                StudentDetailView(student: student)
                    // A fresh page per student, so one student's open sections and sheets don't carry over.
                    .id(student.persistentModelID)
            } else {
                ContentUnavailableView(
                    "Choose a Student",
                    systemImage: "person.crop.circle",
                    description: Text(students.isEmpty ? "Add a student to see their sessions and payments here." : "Their sessions and payments show here.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.background)
            }
        }
        // Both columns stay on screen in portrait too, instead of the list sliding over the student.
        .navigationSplitViewStyle(.balanced)
    }
}

// MARK: - Subviews
extension StudentListView {
    
    // دالة مساعدة لتجنب تكرار الكود
    private func studentLink(for student: Student) -> some View {
        NavigationLink(value: student.persistentModelID) {
            StudentRow(student: student)
        }
        .listRowBackground(rowBackground(for: student))
        .swipeToDelete(question: "Delete \(student.name)?", confirm: "Delete Student") {
            if student.totalPaid > 0 {
                Text("The \(student.totalPaid.formatted(currency: selectedCurrency)) they paid will be deleted too, and they will be removed from every session.")
            } else if !student.attendanceRecords.isEmpty {
                Text("They will be removed from every session.")
            } else {
                nil
            }
        } action: {
            delete(student)
        }
    }
    
    /// On iPad the student shown on the right is tinted in the list, as the badges are.
    private func rowBackground(for student: Student) -> some View {
        ZStack {
            theme.surface
            if student.persistentModelID == selectedID {
                theme.badgeFill(theme.accent)
            }
        }
    }

    /// واجهة تظهر عندما تكون قائمة الطلاب فارغة
    @ViewBuilder
    private var emptyStateView: some View {
        if students.isEmpty {
            ContentUnavailableView(
                "No Students",
                systemImage: "person.2",
                description: Text("Add your first Student to start tracking.")
            )
        } else if filteredAndSortedStudents.isEmpty {
            ContentUnavailableView.search(text: searchText)
        }
    }

    /// أزرار التحكم العلوي (الترتيب والإضافة)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            // قائمة خيارات الترتيب
            Menu {
                Picker("Sort By", selection: $sortOption) {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle")
                    .accessibilityLabel("Sort Students")
            }

            // زر إضافة طالب جديد
            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .accessibilityLabel("New Student")
            }
        }
    }
}

// MARK: - Logic & Helpers
extension StudentListView {
    private func delete(_ student: Student) {
        modelContext.delete(student)
        saveErrors.saveAction(modelContext, failure: String(localized: "Couldn't delete the student."))
    }
}

// MARK: - Supporting Types
enum SortOption: String, CaseIterable {
    case name = "Name"
    case debt = "Still owed"
    case recent = "Latest"
}

// MARK: - StudentRow Component
struct StudentRow: View {
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let student: Student
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils

    var body: some View {
        LargeTextStack {
            VStack(alignment: .leading, spacing: 4) {
                LargeTextStack {
                    Text(student.name)
                        .font(.headline)
                    badgeView
                }
                // إظهار الأرقام إذا كانت موجودة
                contactInfo
            }
            
            RowSpacer()
            
            financialSummaryView
        }
    }
    
    /// وسم الجامعة أو المدرسة (آمن من الكراش)
    @ViewBuilder
    private var badgeView: some View {
        if let subject = StudentRows.latestSubject(of: student) {
            LevelBadge(isUniversity: subject.isUniversity)
        }
    }
    
    /// ملخص الرصيد المالي وحالة الدفع
    private var financialSummaryView: some View {
        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing) {
            Text(student.balanceLabel(currency: selectedCurrency))
                .accessibilityLabel(student.spokenBalance(currency: selectedCurrency))
                .font(.subheadline)
                .bold()
                .wholeAmount()
                .foregroundStyle(student.balance == 0 ? theme.secondaryText : (student.balance < 0 ? theme.danger : theme.success))
            
            PaidOfPrice(paid: student.totalPaid, price: student.totalAgreed, currency: selectedCurrency)
                .font(.caption)
                .foregroundStyle(theme.secondaryText)
        }
    }
    
    @ViewBuilder
    private func parentLine(name: String, phone: String) -> some View {
        if !name.isEmpty { Text("\(name):") }
        Text(ContactLink.display(phone)).wholeAmount()
    }

    /// A line for each number, so neither is cut. A long parent name goes above the number.
    @ViewBuilder
    private var contactInfo: some View {
        let phone = student.phoneNumber ?? ""
        let parentPhone = student.parentPhoneNumber ?? ""
        let parentName = student.parentName ?? ""
        if !phone.isEmpty || !parentPhone.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                if !phone.isEmpty {
                    Text(ContactLink.display(phone)).wholeAmount()
                }
                if !parentPhone.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) { parentLine(name: parentName, phone: parentPhone) }
                        VStack(alignment: .leading, spacing: 2) { parentLine(name: parentName, phone: parentPhone) }
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(theme.secondaryText)
        }
    }
}

// MARK: - Preview
#Preview {
    StudentListView()
        .environment(SaveErrorReporter())
}
