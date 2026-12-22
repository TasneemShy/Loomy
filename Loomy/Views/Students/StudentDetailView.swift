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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(SaveErrorReporter.self) private var saveErrors
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    
    // MARK: - State Properties
    @State private var selectedAttendance: Attendance?
    @State private var isShowingAddSession = false
    @State private var isShowingEdit = false
    @State private var showsAllSessions = false
    @State private var showsAllPayments = false
    @State private var paymentSheet: PaymentSheet?
    @State private var paymentToDelete: Payment?
    /// Set by the edit sheet's Delete button; deleted once the sheet has closed.
    @State private var paymentDeletedFromSheet: Payment?
    @State private var errorMessage: String?
    @FocusState private var isEditingNotes: Bool
    @ScaledMetric(relativeTo: .subheadline) private var paymentIconSize: CGFloat = 32

    /// Rows shown before "Show All", so notes and contact stay close however long the history is.
    private static let shortListCount = 3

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
            StudentContactSection(student: student)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(student.name)
        .readableWidth()
        .navigationBarTitleDisplayMode(.inline)
        // Edits here are made in place; save them when leaving instead of trusting autosave (R3.4).
        .onDisappear { saveNotes() }
        .toolbar { toolbarContent }
        .sheet(item: $selectedAttendance) { record in
            EditPaymentView(attendance: record)
        }
        .sheet(isPresented: $isShowingEdit) {
            StudentFormView(student: student)
                .closesWhenGone(student)
        }
        .sheet(isPresented: $isShowingAddSession) {
            AddSessionView(preSelectedStudent: student)
                .closesWhenGone(student)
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
            Text("This amount will no longer count as paid.")
        }
        .closesWhenGone(student)
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension StudentDetailView {
    @discardableResult
    private func saveNotes() -> Bool {
        saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the student's notes."))
    }
    
    // 1. القسم المالي (الرصيد وإحصائيات الساعات)
    private var financialSummarySection: some View {
        Section("Financial Summary") {
            LargeTextStack {
                Text("Current Balance")
                RowSpacer()
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    PaidOfPrice(paid: student.totalPaid, price: student.totalAgreed, currency: selectedCurrency)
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
        LargeTextStack {
            hourStatItem(label: "In person", value: student.offlineHours, color: theme.inPerson)
            if !dynamicTypeSize.isAccessibilitySize { Divider().frame(height: 30) }
            hourStatItem(label: "Online", value: student.onlineHours, color: theme.online)
            if !dynamicTypeSize.isAccessibilitySize { Divider().frame(height: 30) }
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
        Text(student.balanceLabel(currency: selectedCurrency))
            .accessibilityLabel(student.spokenBalance(currency: selectedCurrency))
            .paymentBadgeStyle(student.balance == 0 ? theme.secondaryText : (student.balance < 0 ? theme.danger : theme.success), theme: theme)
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
            ForEach(showsAllPayments ? payments[...] : payments.prefix(Self.shortListCount)) { payment in
                Button {
                    paymentSheet = .edit(payment)
                } label: {
                    paymentRow(payment)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { paymentToDelete = payment }
                        .tint(theme.danger)
                }
            }
            showAllButton(isOn: $showsAllPayments, count: payments.count, spoken: "Show all \(payments.count) payments")
        }
        .listRowBackground(theme.surface)
    }

    /// Shown only when the short list leaves something out.
    @ViewBuilder
    private func showAllButton(isOn: Binding<Bool>, count: Int, spoken: LocalizedStringKey) -> some View {
        if count > Self.shortListCount {
            Button {
                withAnimation { isOn.wrappedValue.toggle() }
            } label: {
                Text(isOn.wrappedValue ? "Show Less" : "Show All (\(count))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(isOn.wrappedValue ? Text("Show Less") : Text(spoken))
        }
    }

    private func paymentRow(_ payment: Payment) -> some View {
        LargeTextStack(spacing: 12) {
            Image(systemName: payment.method?.systemImage ?? "questionmark.circle")
                .font(.callout)
                .foregroundStyle(theme.success)
                .frame(width: paymentIconSize, height: paymentIconSize)
                .background(theme.badgeFill(theme.success), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(payment.method?.name ?? PaymentMethod.missingName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.text)
                Text(paymentDetails(payment))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }

            RowSpacer()

            Text(payment.amount.formatted(currency: selectedCurrency))
                .font(.subheadline.bold())
                .foregroundStyle(theme.success)
                .fixedSize()
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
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
        var parts = [payment.date.formatted(.gregorian(date: .abbreviated, time: .omitted))]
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
            // A stack, not an overlay, so the box grows with the hint at large text sizes.
            ZStack(alignment: .topLeading) {
                TextEditor(text: Bindable(student).notes)
                    .accessibilityLabel("Student Notes")
                    .focused($isEditingNotes)
                    .frame(minHeight: 100)
                    .font(.body)
                if student.notes.isEmpty {
                    Text("Add study plan, weaknesses, or contact info...")
                        .foregroundStyle(theme.secondaryText)
                        .padding(.leading, 4)
                        .padding(.vertical, 8)
                        .onTapGesture { isEditingNotes = true }
                }
            }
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
                
                ForEach(showsAllSessions ? sortedRecords[...] : sortedRecords.prefix(Self.shortListCount)) { record in
                    Button {
                        selectedAttendance = record
                    } label: {
                        historyRow(for: record, allocation: allocation)
                    }
                    .buttonStyle(.plain)
                }
                showAllButton(isOn: $showsAllSessions, count: sortedRecords.count, spoken: "Show all \(sortedRecords.count) sessions")
            }
        }.listRowBackground(theme.surface)
    }
    
    // سطر الحصة الواحدة في السجل
    private func historyRow(for record: Attendance, allocation: PaymentAllocation<PersistentIdentifier>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            LargeTextStack {
                Text(record.session?.subject?.name ?? Subject.missingName)
                    .font(.headline)
                
                if let isUni = record.session?.subject?.isUniversity {
                    LevelBadge(isUniversity: isUni)
                }
                
                RowSpacer()
                
                PaymentBadge(status: allocation.status(for: record.persistentModelID), agreed: record.agreedAmount, currency: selectedCurrency)
            }
            financialDetailRow(for: record, allocation: allocation)
            
            if let session = record.session {
                LargeTextStack(spacing: 4) {
                    PlaceBadge(isOnline: session.isOnline)
                    GroupSizeBadge(count: session.attendanceRecords.count)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle()) // a plain button ignores taps on its blank parts
    }
    
    // تفاصيل المبلغ والتوقيت أسفل الحصة
    private func financialDetailRow(for record: Attendance, allocation: PaymentAllocation<PersistentIdentifier>) -> some View {
        let id = record.persistentModelID
        return
        LargeTextStack {
            HStack {
                Text(record.session?.date.formatted(.gregorian(date: .abbreviated, time: .omitted)) ?? "")
                Text("•")
                Text("\(record.session?.hours.formatted() ?? "0")h")
            }
            RowSpacer()
            PaidOfPrice(paid: allocation.paid(for: id), price: record.agreedAmount, currency: selectedCurrency)
        }
        .font(.caption)
        .foregroundStyle(theme.secondaryText)
    }

    // محتوى الـ Toolbar
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        // The notes are the only text typed on this page, and Return adds a line there.
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { isEditingNotes = false }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                // A failed save in the form undoes everything unsaved, so the notes go first.
                if saveNotes() { isShowingEdit = true }
            } label: {
                Image(systemName: "pencil")
            }
            .accessibilityLabel("Edit Student")
        }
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
                    .accessibilityLabel("New Session")
            }
        }
    }
}
