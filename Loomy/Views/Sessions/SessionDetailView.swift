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
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension SessionDetailView {
    
    /// القسم الأول: معلومات الحصة الأساسية (المادة، التوقيت، المدة)
    private var sessionInfoSection: some View {
        Section("Session Info") {
            HStack {
                Label("Subject", systemImage: "book")
                Spacer()
                Text(session.subject?.name ?? "Unknown")
                    .bold()
            }
            
            HStack {
                Label("Level", systemImage: "graduationcap")
                Spacer()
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
            HStack {
                VStack(alignment: .leading) {
                    Text(record.student?.name ?? "Unknown Student")
                        .font(.headline)
                    
                    statusText(status, agreed: record.agreedAmount)
                        .font(.caption2)
                        .foregroundStyle(status == .paid ? theme.success : theme.danger)
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("\(paid.formatted(currency: selectedCurrency)) / \(record.agreedAmount.formatted(currency: selectedCurrency))")
                        .font(.subheadline)
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(theme.secondaryText)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Logic & Helpers
extension SessionDetailView {
    
    private func statusText(_ status: PaymentStatus, agreed: Decimal) -> Text {
        switch status {
        case .paid: Text("Paid in Full")
        case .partial(let remaining): Text("Pending: \(remaining.formatted(currency: selectedCurrency))")
        case .unpaid: Text("Unpaid: \(agreed.formatted(currency: selectedCurrency))")
        }
    }

    /// Re-prices everyone after the session's hours or type changed; custom prices keep their own rate.
    private func repriceAttendances(previousHours: Double) {
        SessionPayments.repriceAttendances(of: session, previousHours: previousHours)
    }
}
