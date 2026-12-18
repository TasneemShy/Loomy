//
//  SessionsListView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct SessionsListView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    @Query(sort: \Session.date, order: .reverse) private var sessions: [Session]
    
    // MARK: - State Properties
    @State private var isShowingAddSheet = false
    @State private var sortOption: SessionSortOption = .date
    @State private var selectedDate = Date() // التاريخ المختار
    
    // MARK: - Computed Properties
    private var displayedSessions: [Session] {
        // المرحلة الأولى: التصفية حسب التاريخ (Filtering)
        let filtered = sessions.filter { session in
            Calendar.current.isDate(session.date, inSameDayAs: selectedDate)
        }
        
        // المرحلة الثانية: الترتيب (Sorting)
        var result = filtered
        switch sortOption {
        case .date:
            // بما أنهم بنفس اليوم، الترتيب هنا سيكون حسب "الوقت" (الساعة)
            result.sort { $0.date > $1.date }
        case .subject:
            result.sort { ($0.subject?.name ?? "Z") < ($1.subject?.name ?? "Z") }
        case .online:
            result.sort { ($0.isOnline ? 0 : 1) > ($1.isOnline ? 0 : 1) }
        }
        
        return result
    }
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            // شلنا الـ VStack واستخدمنا الـ List عشان تحضن الشاشة كلها
            List {
                // 1. التقويم الذكي (صار جوا الـ List عشان ينزل ويطلع مع السكرول)
                // Inner padding keeps the month title and arrows off the card's rounded edges.
                LoomyCalendar(selectedDate: $selectedDate)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                // إخفاء خصائص سطر القائمة عشان يبين كأنه Header مستقل
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                
                // 2. قائمة الحصص
                if displayedSessions.isEmpty {
                    // حالة لا يوجد حصص (Empty State)
                    contentUnavailableView
                        .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else {
                    // عرض الحصص المفلترة
                    Section("Sessions for \(selectedDate.formatted(date: .abbreviated, time: .omitted))") {
                        ForEach(displayedSessions) { session in
                            NavigationLink(destination: SessionDetailView(session: session)) {
                                SessionRow(session: session)
                            }
                        }
                        .onDelete(perform: deleteSessions) // الحذف رح يضل شغال 100%
                        .listRowBackground(theme.surface)
                    }
                }
            }
            .applyLoomyTheme() // تطبيق الثيم الموحد
            .navigationTitle("Schedule")
            .background(theme.background) // خلفية الصفحة كاملة
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { AddSessionView(initialDate: selectedDate) }
        }
    }
}

// MARK: - Subviews
extension SessionsListView {
    
    /// واجهة تظهر عندما لا توجد حصص مسجلة
    @ViewBuilder
    private var emptyStateOverlay: some View {
        if sessions.isEmpty {
            ContentUnavailableView(
                "No Sessions",
                systemImage: "calendar.badge.plus",
                description: Text("Record your first tutoring session to start tracking.")
            )
        }
    }
    
    /// أزرار التحكم العلوي (الترتيب والإضافة)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            // قائمة الترتيب
            Menu {
                Picker("Sort Sessions", selection: $sortOption) {
                    ForEach(SessionSortOption.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down.circle")
            }

            // زر إضافة حصة جديدة
            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
            }
        }
    }
}

// MARK: - Logic & Helpers
extension SessionsListView {
    /// Short enough to sit between the calendar and the tab bar without scrolling.
    private var contentUnavailableView: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.title2)
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Calendar.current.isDateInToday(selectedDate)
                     ? "No sessions today"
                     : "No sessions on \(selectedDate.formatted(date: .abbreviated, time: .omitted))")
                    .font(.headline)
                Text("Tap another date or add a new session.")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
    
    private func deleteSessions(offsets: IndexSet) {
        for index in offsets {
            SessionPayments.delete(sessions[index], in: modelContext)
        }
        saveErrors.saveAction(modelContext, failure: String(localized: "Couldn't delete the session."))
    }
}

// MARK: - Supporting Types
enum SessionSortOption: String, CaseIterable {
    case date = "Latest"
    case subject = "Subject"
    case online = "In person/Online"
}

// MARK: - SessionRow Component
struct SessionRow: View {
    @Environment(\.theme) private var theme
    let session: Session
    
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            // السطر الأول: المادة والمستوى والتاريخ
            HStack {
                Text(session.subject?.name ?? "DELETED SUBJECT")
                    .font(.headline)
                
                LevelBadge(isUniversity: session.subject?.isUniversity == true)
                
                Spacer()
                
                Text(session.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            
            // السطر الثاني: أسماء الطلاب وحالة الحصة
            HStack {
                if !session.attendanceRecords.isEmpty {
                    Text(session.attendanceRecords.compactMap { $0.student?.name }.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    PlaceBadge(isOnline: session.isOnline)
                    GroupSizeBadge(count: session.attendanceRecords.count)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
