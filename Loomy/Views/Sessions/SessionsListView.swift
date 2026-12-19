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
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @State private var isShowingAddSheet = false
    @State private var sessionToDelete: Session?
    @State private var sortOption: SessionSortOption = .date
    @State private var selectedDate = Date() // التاريخ المختار
    
    // MARK: - Computed Properties
    private var displayedSessions: [Session] {
        SessionRows.rows(of: sessions, on: selectedDate, sortedBy: sortOption)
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
                        .listRowInsets(EdgeInsets(top: 28, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } else {
                    // عرض الحصص المفلترة
                    Section("Sessions for \(selectedDate.formatted(.gregorian(date: .abbreviated, time: .omitted)))") {
                        ForEach(displayedSessions) { session in
                            NavigationLink(destination: SessionDetailView(session: session)) {
                                SessionRow(session: session)
                            }
                            .swipeActions {
                                // No destructive role: it makes the row leave at once, taking the question with it.
                                Button("Delete", systemImage: "trash") { sessionToDelete = session }
                                    .tint(theme.danger)
                            }
                            // On the row, so the question points at the session it is about.
                            .confirmationDialog("Delete this session?", isPresented: Binding(
                                get: { sessionToDelete == session }, set: { if !$0 { sessionToDelete = nil } }
                            ), titleVisibility: .visible) {
                                Button("Delete Session", role: .destructive) { delete(session) }
                            } message: {
                                let paid = SessionPayments.paymentsDeleted(with: session).reduce(0) { $0 + $1.amount }
                                if paid > 0 {
                                    Text("The \(paid.formatted(currency: selectedCurrency)) paid for it will be deleted too.")
                                }
                            }
                        }
                        .listRowBackground(theme.surface)
                    }
                }
            }
            .applyLoomyTheme() // تطبيق الثيم الموحد
            .startsAtTop(in: .sessions)
            .navigationTitle("Schedule")
            .toolbarTitleDisplayMode(.inlineLarge)
            .background(theme.background) // خلفية الصفحة كاملة
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { AddSessionView(initialDate: selectedDate) }
        }
    }
}

// MARK: - Subviews
extension SessionsListView {
    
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
                    .accessibilityLabel("Sort Sessions")
            }

            // زر إضافة حصة جديدة
            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .accessibilityLabel("New Session")
            }
        }
    }
}

// MARK: - Logic & Helpers
extension SessionsListView {
    /// Sits right under the calendar, so it shows above the tab bar without scrolling.
    private var contentUnavailableView: some View {
        VStack(spacing: 6) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(theme.accent)
                .accessibilityHidden(true)
            Text(Calendar.current.isDateInToday(selectedDate)
                 ? "No Sessions Today"
                 : "No Sessions on \(selectedDate.formatted(.gregorian(date: .abbreviated, time: .omitted)))")
                .font(.headline)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
    
    private func delete(_ session: Session) {
        SessionPayments.delete(session, in: modelContext)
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let session: Session
    
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            // السطر الأول: المادة والمستوى والتاريخ
            LargeTextStack {
                Text(session.subject?.name ?? Subject.missingName)
                    .font(.headline)
                
                if let subject = session.subject {
                    LevelBadge(isUniversity: subject.isUniversity)
                }
                
                RowSpacer()
                
                Text(session.date.formatted(.gregorian(date: .abbreviated, time: .omitted)))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            
            // السطر الثاني: أسماء الطلاب وحالة الحصة
            LargeTextStack {
                if !session.attendanceRecords.isEmpty {
                    Text(session.attendanceRecords.compactMap { $0.student?.name }.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                }
                
                RowSpacer()
                
                LargeTextStack(spacing: 4) {
                    PlaceBadge(isOnline: session.isOnline)
                    GroupSizeBadge(count: session.attendanceRecords.count)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
