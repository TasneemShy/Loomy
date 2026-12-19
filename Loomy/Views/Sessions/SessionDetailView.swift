//
//  SessionDetailView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct SessionDetailView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Bindable var session: Session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(SaveErrorReporter.self) private var saveErrors
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    
    // MARK: - State Properties
    @Query(sort: \Subject.name) private var subjects: [Subject]
    @State private var selectedAttendance: Attendance?
    @State private var recordToRemove: Attendance?
    @State private var isShowingAddStudents = false

    // MARK: - Main Body
    var body: some View {
        List {
            sessionInfoSection
            attendanceSection
        }
        .navigationTitle("Session Details")
        .navigationBarTitleDisplayMode(.inline)
        // Edits here are made in place; save them when leaving instead of trusting autosave (R3.4).
        .onDisappear {
            saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the session."))
        }
        .sheet(item: $selectedAttendance) { record in
            EditPaymentView(attendance: record)
        }
        .sheet(isPresented: $isShowingAddStudents) { AddStudentsView(session: session) }
        .closesWhenGone(session)
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension SessionDetailView {
    
    /// القسم الأول: معلومات الحصة الأساسية (المادة، التوقيت، المدة)
    private var sessionInfoSection: some View {
        Section("Session Info") {
            Picker(selection: subjectChoice) {
                if session.subject == nil {
                    Text(Subject.missingName).tag(nil as Subject?)
                }
                ForEach(subjects) { subject in
                    Text("\(subject.name) (\(subject.isUniversity ? "Uni" : "School"))").tag(subject as Subject?)
                }
            } label: {
                Label("Subject", systemImage: "book")
            }
            
            Toggle(isOn: $session.isOnline) {
                Label("Online Session", systemImage: "globe")
            }
            .onChange(of: session.isOnline) { repriceAttendances(previousHours: session.hours) }
            
            DatePicker("Date", selection: $session.date, displayedComponents: .date)
                .onChange(of: session.date) { SessionPayments.sessionDateChanged(session) }
            
            Stepper("Duration: \(session.hours.formatted(.number.precision(.fractionLength(0...1))))h",
                    value: $session.hours, in: 0.5...10, step: 0.5)
            .onChange(of: session.hours) { oldHours, _ in repriceAttendances(previousHours: oldHours) }
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثاني: قائمة الطلاب وحالة الدفع لكل طالب
    private var attendanceSection: some View {
        Section("Attendance & Payments") {
            if session.attendanceRecords.isEmpty {
                Text("No students added to this session.")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            } else {
                ForEach(session.attendanceRecords) { record in
                    attendanceRow(for: record)
                        .swipeActions {
                            // No destructive role: it makes the row leave at once, taking the question with it.
                            Button("Remove", systemImage: "person.badge.minus") { recordToRemove = record }
                                .tint(theme.danger)
                        }
                        .confirmationDialog("Remove this student?", isPresented: Binding(
                            get: { recordToRemove == record }, set: { if !$0 { recordToRemove = nil } }
                        ), titleVisibility: .visible) {
                            Button("Remove \(record.student?.name ?? "Unknown Student")", role: .destructive) { remove(record) }
                        } message: {
                            let paid = SessionPayments.recordedAmount(for: record)
                            if paid > 0 {
                                Text("The \(paid.formatted(currency: selectedCurrency)) paid stays on their balance.")
                            }
                        }
                }
            }
            Button { isShowingAddStudents = true } label: {
                Label("Add Students", systemImage: "person.badge.plus")
            }
        }.listRowBackground(theme.surface)
    }
    
    /// تصميم سطر الطالب داخل القائمة
    private func attendanceRow(for record: Attendance) -> some View {
        // One allocation per row instead of one per value shown.
        let allocation = record.student?.allocation
        let id = record.persistentModelID
        let status = allocation?.status(for: id) ?? (record.agreedAmount > 0 ? .unpaid : .paid)
        let paid = allocation?.paid(for: id) ?? 0
        return Button {
            selectedAttendance = record
        } label: {
            LargeTextStack {
                Text(record.student?.name ?? "Unknown Student")
                    .font(.headline)
                
                RowSpacer()
                
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                    PaymentBadge(status: status, agreed: record.agreedAmount, currency: selectedCurrency)
                    PaidOfPrice(paid: paid, price: record.agreedAmount, currency: selectedCurrency)
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "chevron.forward")
                        .font(.caption2)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle()) // a plain button ignores taps on its blank parts
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Logic & Helpers
extension SessionDetailView {
    private var subjectChoice: Binding<Subject?> {
        Binding { session.subject } set: { subject in
            if let subject { SessionChanges.setSubject(subject, of: session) }
        }
    }

    private func remove(_ record: Attendance) {
        SessionChanges.remove(record, in: modelContext)
        saveErrors.saveAction(modelContext, failure: String(localized: "Couldn't remove the student."))
    }

    /// Re-prices everyone after the session's hours or type changed; custom prices keep their own rate.
    private func repriceAttendances(previousHours: Double) {
        SessionPayments.repriceAttendances(of: session, previousHours: previousHours)
    }
}
