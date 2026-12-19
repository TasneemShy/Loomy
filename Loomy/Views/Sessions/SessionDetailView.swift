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
    @State private var selectedAttendance: Attendance?

    // MARK: - Main Body
    var body: some View {
        List {
            sessionInfoSection
            attendanceSection
        }
        .navigationTitle("Session Details")
        // Edits here are made in place; save them when leaving instead of trusting autosave (R3.4).
        .onDisappear {
            saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the session."))
        }
        .sheet(item: $selectedAttendance) { record in
            EditPaymentView(attendance: record)
        }
        .closesWhenGone(session)
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension SessionDetailView {
    
    /// القسم الأول: معلومات الحصة الأساسية (المادة، التوقيت، المدة)
    private var sessionInfoSection: some View {
        Section("Session Info") {
            LargeTextStack {
                Label("Subject", systemImage: "book")
                RowSpacer()
                Text(session.subject?.name ?? "Unknown")
                    .bold()
            }
            
            LargeTextStack {
                Label("Level", systemImage: "graduationcap")
                RowSpacer()
                Text(session.subject?.isUniversity == true ? "University" : "School")
                    .foregroundStyle(session.subject?.isUniversity == true ? theme.university : theme.school)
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
                }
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
                    Text("\(paid.formatted(currency: selectedCurrency)) / \(record.agreedAmount.formatted(currency: selectedCurrency))")
                        .font(.caption)
                        .wholeAmount()
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityLabel("\(paid.formatted(currency: selectedCurrency)) paid of \(record.agreedAmount.formatted(currency: selectedCurrency))")
                }
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "chevron.right")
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
    
    /// Re-prices everyone after the session's hours or type changed; custom prices keep their own rate.
    private func repriceAttendances(previousHours: Double) {
        SessionPayments.repriceAttendances(of: session, previousHours: previousHours)
    }
}
