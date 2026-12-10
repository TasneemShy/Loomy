//
//  StudentDetailView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct StudentDetailView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    let student: Student
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    
    // MARK: - State Properties
    @State private var selectedAttendance: Attendance?
    @State private var isShowingAddSession = false
    @State private var paymentSheet: PaymentSheet?
    @State private var paymentToDelete: Payment?
    /// Set by the edit sheet's Delete button; deleted once the sheet has closed.
    @State private var paymentDeletedFromSheet: Payment?
    @State private var errorMessage: String?
    @ScaledMetric(relativeTo: .subheadline) private var paymentIconSize: CGFloat = 32

    /// The record-payment sheet, for a new payment or an existing one.
    private enum PaymentSheet: Identifiable {
        case new
        case edit(Payment)

        var id: PersistentIdentifier? {
            switch self {
            case .new: nil
            case .edit(let payment): payment.persistentModelID
            }
        }
    }
    
    // MARK: - Main Body
    var body: some View {
        List {
            financialSummarySection
            sessionHistorySection
            paymentsSection
            notesSection
        }
        .navigationTitle(student.name)
        // Edits here are made in place; save them when leaving instead of trusting autosave (R3.4).
        .onDisappear {
            saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the student's notes."))
        }
        .toolbar { toolbarContent }
        .sheet(item: $selectedAttendance) { record in
            EditPaymentView(attendance: record)
        }
        .sheet(isPresented: $isShowingAddSession) {
            AddSessionView(preSelectedStudent: student)
        }
        .sheet(item: $paymentSheet, onDismiss: {
            if let payment = paymentDeletedFromSheet {
                paymentDeletedFromSheet = nil
                deletePayment(payment)
            }
        }) { sheet in
            switch sheet {
            case .new: RecordPaymentView(student: student)
            case .edit(let payment):
                RecordPaymentView(student: student, payment: payment) { paymentDeletedFromSheet = $0 }
            }
        }
        .alert("Couldn't delete", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Delete this payment?", isPresented: Binding(
            get: { paymentToDelete != nil }, set: { if !$0 { paymentToDelete = nil } }
        ), titleVisibility: .visible, presenting: paymentToDelete) { payment in
            Button("Delete \(payment.amount.formatted(currency: selectedCurrency))", role: .destructive) {
                deletePayment(payment)
            }
        } message: { _ in
            Text("\(student.name)'s balance goes back up by this amount.")
        }
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension StudentDetailView {
    
    // 1. القسم المالي (الرصيد وإحصائيات الساعات)
    private var financialSummarySection: some View {
        Section("Financial Summary") {
            HStack {
                Text("Current Balance")
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(student.totalPaid.formatted(currency: selectedCurrency)) / \(student.totalAgreed.formatted(currency: selectedCurrency))")
                        .font(.subheadline)
                        .bold()
                    
                    balanceBadge
                }
            }
            hoursStatsBar
        }
        .listRowBackground(theme.surface)
    }
    
    // شريط إحصائيات الساعات (أفقي)
    private var hoursStatsBar: some View {
        HStack(alignment: .center) {
            hourStatItem(label: "Offline", value: student.offlineHours, color: theme.offline)
            Divider().frame(height: 30)
            hourStatItem(label: "Online", value: student.onlineHours, color: theme.online)
            Divider().frame(height: 30)
            hourStatItem(label: "Total", value: student.totalHours, color: .primary)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }

    // خلية إحصائية واحدة
    private func hourStatItem(label: String, value: Double, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(theme.secondaryText)
                .textCase(.uppercase)
            
            Text("\(value.formatted())")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
    }

    // وسم حالة الرصيد
    private var balanceBadge: some View {
        Group {
            if student.balance < 0 {
                Text("Need: \((-student.balance).formatted(currency: selectedCurrency))")
                    .foregroundStyle(theme.danger)
            } else if student.balance > 0 {
                Text("Extra: \(student.balance.formatted(currency: selectedCurrency))")
                    .foregroundStyle(theme.success)
            } else {
                Text("Settled")
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .font(.caption2)
        .fontWeight(.bold)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            student.balance == 0 ? theme.badgeFill(theme.secondaryText) :
            (student.balance < 0 ? theme.badgeFill(theme.danger) : theme.badgeFill(theme.success))
        )
        .clipShape(Capsule())
    }
    
    /// Payment history, newest first, with the button to record a new one (R2.4).
    private var paymentsSection: some View {
        Section("Payments") {
            Button {
                paymentSheet = .new
            } label: {
                Label("Record Payment", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .foregroundStyle(theme.accent)
            }

            let payments = student.payments.sorted { ($0.date, $0.amount) > ($1.date, $1.amount) }
            if payments.isEmpty {
                Text("No payments yet.")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            ForEach(payments) { payment in
                Button {
                    paymentSheet = .edit(payment)
                } label: {
                    paymentRow(payment)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { paymentToDelete = payment }
                }
            }
        }
        .listRowBackground(theme.surface)
    }

    private func paymentRow(_ payment: Payment) -> some View {
        HStack(spacing: 12) {
            Image(systemName: payment.method?.systemImage ?? "questionmark.circle")
                .font(.callout)
                .foregroundStyle(theme.success)
                .frame(width: paymentIconSize, height: paymentIconSize)
                .background(theme.badgeFill(theme.success), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(payment.method?.name ?? String(localized: "Method not recorded"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.text)
                Text(paymentDetails(payment))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }

            Spacer()

            Text(payment.amount.formatted(currency: selectedCurrency))
                .font(.subheadline.bold())
                .foregroundStyle(theme.success)
                .fixedSize()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the payment to edit or delete it")
    }

    private func deletePayment(_ payment: Payment) {
        PaymentBook.delete(payment, in: modelContext)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = error.localizedDescription
        }
    }

    /// "1 Dec 2026 · for Java, Math · note". Each subject is named once.
    private func paymentDetails(_ payment: Payment) -> String {
        var parts = [payment.date.formatted(date: .abbreviated, time: .omitted)]
        var seen = Set<String>()
        let subjects = payment.attendances.compactMap { $0.session?.subject?.name }.filter { seen.insert($0).inserted }
        if !subjects.isEmpty {
            parts.append(String(localized: "for \(subjects.formatted(.list(type: .and)))"))
        }
        if !payment.note.isEmpty { parts.append(payment.note) }
        return parts.joined(separator: " · ")
    }

    // 2. قسم الملاحظات
    private var notesSection: some View {
        Section("Student Notes") {
            TextEditor(text: Bindable(student).notes)
                .frame(minHeight: 100)
                .font(.body)
                .overlay(
                    Group {
                        if student.notes.isEmpty {
                            Text("Add study plan, weaknesses, or contact info...")
                                .foregroundStyle(theme.secondaryText)
                                .padding(.leading, 4)
                                .padding(.top, 8)
                        }
                    }, alignment: .topLeading
                )
        }.listRowBackground(theme.surface)
    }
    
    // 3. قسم سجل الحصص التاريخي
    private var sessionHistorySection: some View {
        Section("Session History") {
            if student.attendanceRecords.isEmpty {
                Text("No sessions recorded yet.")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            } else {
                let sortedRecords = student.attendanceRecords.sorted(by: {
                    ($0.session?.date ?? Date()) > ($1.session?.date ?? Date())
                })
                // One allocation for the whole list, not one per row.
                let allocation = student.allocation
                
                ForEach(sortedRecords) { record in
                    Button {
                        selectedAttendance = record
                    } label: {
                        historyRow(for: record, allocation: allocation)
                    }
                    .buttonStyle(.plain)
                }
            }
        }.listRowBackground(theme.surface)
    }
    
    // سطر الحصة الواحدة في السجل
    private func historyRow(for record: Attendance, allocation: PaymentAllocation<PersistentIdentifier>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(record.session?.subject?.name ?? "Unknown")
                    .font(.headline)
                
                if let isUni = record.session?.subject?.isUniversity {
                    Text(isUni ? "Uni" : "School")
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .font(.system(size: 10, weight: .bold))
                        .background(isUni ? theme.badgeFill(theme.university) : theme.badgeFill(theme.school))
                        .foregroundColor(isUni ? theme.university : theme.school)
                        .clipShape(Capsule())
                    
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    if let isOnline = record.session?.isOnline {
                        statusBadge(text: isOnline ? "On" : "Off",
                                    icon: isOnline ? "globe" : "house.fill",
                                    color: isOnline ? theme.online : theme.offline)
                    }
                    
                    if let studentCount = record.session?.attendanceRecords.count {
                        statusBadge(text: studentCount > 1 ? "\(studentCount)" : "1",
                                    icon: studentCount > 1 ? "person.2.fill" : "person.fill",
                                    color: studentCount > 1 ? theme.group : theme.solo)
                    }
                }
            }
            financialDetailRow(for: record, allocation: allocation)
        }
        .padding(.vertical, 4)
    }
    
    // الوسوم الصغيرة (On/Off, Solo/Group)
    private func statusBadge(text: String, icon: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.system(size: 10, weight: .bold))
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(theme.badgeFill(color))
        .foregroundColor(color)
        .clipShape(Capsule())
    }
    
    // تفاصيل المبلغ والتوقيت أسفل الحصة
    private func financialDetailRow(for record: Attendance, allocation: PaymentAllocation<PersistentIdentifier>) -> some View {
        let id = record.persistentModelID
        return
        HStack {
            Text(record.session?.date.formatted(date: .abbreviated, time: .omitted) ?? "")
            Text("•")
            Text("\(record.session?.hours.formatted() ?? "0")h")
            Spacer()
            Text("Paid: \(allocation.paid(for: id).formatted(currency: selectedCurrency))")
                .bold()
                .foregroundStyle(allocation.status(for: id) == .paid ? theme.success : theme.danger)
            Text("/")
            Text(record.agreedAmount.formatted(currency: selectedCurrency)).bold()
        }
        .font(.caption)
        .foregroundStyle(theme.secondaryText)
    }

    // محتوى الـ Toolbar
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            let statement = Statement(student: student, currency: selectedCurrency)
            ShareLink(item: StatementFile(statement: statement), preview: SharePreview(statement.fileName + ".pdf")) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Share Statement")
            .accessibilityHint("Shares \(student.name)'s sessions, payments and balance as a PDF")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isShowingAddSession = true
            } label: {
                Image(systemName: "plus")
            }
        }
    }
}
