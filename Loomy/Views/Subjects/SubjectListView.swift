//
//  SubjectListView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct SubjectListView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    @Query(sort: \Subject.name) private var subjects: [Subject]
    
    // MARK: - State Properties
    @State private var isShowingAddSheet = false

    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            List {
                ForEach(subjects) { subject in
                    NavigationLink(destination: SubjectDetailView(subject: subject)) {
                        SubjectRow(subject: subject)
                    }
                    .swipeToDelete(question: "Delete \(subject.name)?", confirm: "Delete Subject") {
                        subject.sessions.isEmpty ? nil : Text("Its sessions and their prices stay.")
                    } action: {
                        delete(subject)
                    }
                }
                .listRowBackground(theme.surface)
            }
            .startsAtTop(in: .subjects)
            .navigationTitle("Subjects")
            .readableWidth()
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar { toolbarContent }
            .sheet(isPresented: $isShowingAddSheet) { AddSubjectView() }
            .overlay { emptyStateOverlay }
            .applyLoomyTheme()
        }
    }
}

// MARK: - Subviews
extension SubjectListView {
    
    /// واجهة تظهر عندما لا توجد مواد مضافة
    @ViewBuilder
    private var emptyStateOverlay: some View {
        if subjects.isEmpty {
            ContentUnavailableView {
                Label("No Subjects", systemImage: "book.closed")
            } description: {
                Text("Add the subjects you teach and set your 4 different rates.")
            }
        }
    }
    
    /// أزرار التحكم العلوي
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isShowingAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .accessibilityLabel("New Subject")
            }
        }
    }
}

// MARK: - Logic & Helpers
extension SubjectListView {
    private func delete(_ subject: Subject) {
        modelContext.delete(subject)
        saveErrors.saveAction(modelContext, failure: String(localized: "Couldn't delete the subject."))
    }
}

// MARK: - SubjectRow Component
struct SubjectRow: View {
    @Environment(\.theme) private var theme
    let subject: Subject
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            LargeTextStack {
                Text(subject.name)
                    .font(.headline)
                
                LevelBadge(isUniversity: subject.isUniversity)
            }
            
            ratesSummaryText
        }
        .padding(.vertical, 2)
    }
    
    // نص ملخص الأسعار الأربعة
    private var ratesSummaryText: some View {
        // In person / online hourly rate, in the chosen currency (cents shown only when there are any).
        Text("Solo \(rate(subject.offlineSoloRate))/\(rate(subject.onlineSoloRate)) · Group \(rate(subject.offlineGroupRate))/\(rate(subject.onlineGroupRate))")
            .font(.caption2)
            .foregroundStyle(theme.secondaryText)
            .accessibilityLabel("Hourly rates, in person and online: solo \(rate(subject.offlineSoloRate)) and \(rate(subject.onlineSoloRate)), group \(rate(subject.offlineGroupRate)) and \(rate(subject.onlineGroupRate))")
    }

    private func rate(_ value: Double) -> String {
        Money.decimal(value).formatted(currency: selectedCurrency)
    }
}

// MARK: - Preview
#Preview {
    SubjectListView()
        .environment(SaveErrorReporter())
}
