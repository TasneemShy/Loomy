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
                            .onDelete { deleteStudents(at: $0, from: section.value) }
                        }
                    }
                    .listRowBackground(theme.surface)
                } else {
                    let rows = filteredAndSortedStudents
                    ForEach(rows) { student in
                        NavigationLink(destination: StudentDetailView(student: student)) {
                            StudentRow(student: student)
                        }
                    }
                    .onDelete { deleteStudents(at: $0, from: rows) }
                    .listRowBackground(theme.surface)
                }
            }
            .startsAtTop(in: .students)
            .navigationTitle("Students")
            .searchable(text: $searchText, prompt: "Search for a student...")
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { AddStudentView() }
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
            }

            // زر إضافة طالب جديد
            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
            }
        }
    }
}

// MARK: - Logic & Helpers
extension StudentListView {
    private func deleteStudents(at offsets: IndexSet, from rows: [Student]) {
        StudentRows.delete(at: offsets, from: rows, in: modelContext)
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
        let validRecords = student.attendanceRecords.filter { $0.session != nil }
        
        if let lastRecord = validRecords.sorted(by: { ($0.session?.date ?? .distantPast) > ($1.session?.date ?? .distantPast) }).first,
           let subject = lastRecord.session?.subject {
            
            LevelBadge(isUniversity: subject.isUniversity)
        } else {
            EmptyView()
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
            
            HStack(spacing: 4) {
                Text(student.totalPaid.formatted(currency: selectedCurrency))
                Text("/")
                Text(student.totalAgreed.formatted(currency: selectedCurrency))
            }
            .font(.caption)
            .wholeAmount()
            .foregroundStyle(theme.secondaryText)
        }
    }
    
    /// One line, or a line for each number at the accessibility text sizes so none is cut or split.
    @ViewBuilder
    private var contactInfo: some View {
        if let displayInfo = formattedContactInfo {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    if let phone = student.phoneNumber, !phone.isEmpty {
                        Text(phone).wholeAmount()
                    }
                    if let parentPhone = student.parentPhoneNumber, !parentPhone.isEmpty {
                        if let name = student.parentName, !name.isEmpty { Text("\(name):") }
                        Text(parentPhone).wholeAmount()
                    }
                } else {
                    Text(displayInfo).lineLimit(1)
                }
            }
            .font(.caption2)
            .foregroundStyle(theme.secondaryText)
        }
    }

    // دالة مساعدة لتنسيق النص (رقم الطالب ، رقم الأهل)
    private var formattedContactInfo: String? {
        var info: [String] = []
        
        // 1. إضافة رقم الطالب إذا وجد
        if let phone = student.phoneNumber, !phone.isEmpty {
            info.append(phone)
        }
        
        // 2. إضافة معلومات ولي الأمر (الاسم + الرقم) إذا وجدوا
        if let parentPhone = student.parentPhoneNumber, !parentPhone.isEmpty {
            if let pName = student.parentName, !pName.isEmpty {
                // شكل النص: "اسم الأهل: الرقم"
                info.append("\(pName): \(parentPhone)")
            } else {
                // في حال وجود الرقم بدون اسم
                info.append(parentPhone)
            }
        }
        
        return info.isEmpty ? nil : info.joined(separator: " , ")
    }
}

// MARK: - Preview
#Preview {
    StudentListView()
        .environment(SaveErrorReporter())
}
