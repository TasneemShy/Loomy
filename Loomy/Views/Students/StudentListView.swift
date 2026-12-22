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
    
    // MARK: - State Properties
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @State private var searchText = ""
    @State private var isShowingAddSheet = false
    @State private var sortOption: SortOption = .name

    // MARK: - Computed Properties
    /// منطق الفلترة والترتيب المدمج
    var filteredAndSortedStudents: [Student] {
        StudentRows.rows(of: students, matching: searchText, sortedBy: sortOption)
    }
    
    var groupedStudents: [(key: Character, value: [Student])] {
        StudentRows.sections(of: filteredAndSortedStudents)
    }

    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            List {
                if sortOption == .name && searchText.isEmpty {
                    // الحالة 1: تقسيم أبجدي (فقط عند الترتيب بالاسم وبدون بحث)
                    ForEach(groupedStudents, id: \.key) { section in
                        Section(header: Text(String(section.key))) {
                            ForEach(section.value) { student in
                                studentLink(for: student)
                            }
                        }
                    }
                    .listRowBackground(theme.surface)
                } else {
                    ForEach(filteredAndSortedStudents) { student in
                        studentLink(for: student)
                    }
                    .listRowBackground(theme.surface)
                }
            }
            .startsAtTop(in: .students)
            .navigationTitle("Students")
            .readableWidth()
            .toolbarTitleDisplayMode(.inlineLarge)
            .searchable(text: $searchText, prompt: "Search for a student...")
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { StudentFormView() }
            .overlay { emptyStateView }
            .applyLoomyTheme()
        }
    }
}

// MARK: - Subviews
extension StudentListView {
    
    // دالة مساعدة لتجنب تكرار الكود
    private func studentLink(for student: Student) -> some View {
        NavigationLink(destination: StudentDetailView(student: student)) {
            StudentRow(student: student)
        }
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
    
    /// A line for each number, so neither is cut. A long parent name gives way to the number.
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
                    LargeTextStack(spacing: 4) {
                        if !parentName.isEmpty {
                            Text("\(parentName):")
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                        }
                        Text(ContactLink.display(parentPhone))
                            .wholeAmount()
                            .layoutPriority(1)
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
