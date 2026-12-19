//
//  RecordPaymentView.swift
//  Loomy
//
//  Records a new payment from a student, or edits / deletes an existing one (R2.3, Q3: always editable).
//

import SwiftUI
import SwiftData

struct RecordPaymentView: View {
    let student: Student
    /// nil records a new payment.
    let payment: Payment?
    /// Deletes `payment` once this sheet has closed; the sheet itself never deletes the model it shows.
    let requestDelete: (Payment) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @Query private var methods: [PaymentMethod]

    @State private var amountText = ""
    /// Once the user types an amount, picking sessions no longer changes it.
    @State private var amountEditedByHand = false
    @State private var date = Date.now
    @State private var methodID: PersistentIdentifier?
    @State private var selectedSessionIDs: Set<PersistentIdentifier> = []
    @State private var note = ""
    @State private var linkable: [Attendance] = []
    @State private var errorMessage: String?
    @State private var isConfirmingDelete = false
    @State private var isFilled = false

    init(student: Student, payment: Payment? = nil, requestDelete: @escaping (Payment) -> Void = { _ in }) {
        self.student = student
        self.payment = payment
        self.requestDelete = requestDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                methodSection
                sessionsSection
                noteSection
                if payment != nil { deleteSection }
            }
            .applyLoomyTheme()
            .navigationTitle(payment == nil ? "Record Payment" : "Edit Payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear(perform: fillForm)
            .alert("Couldn't save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .confirmationDialog("Delete this payment?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete Payment", role: .destructive, action: deletePayment)
            } message: {
                Text("\(student.name)'s balance goes back up by this amount.")
            }
        }
        .closesWhenGone(student)
    }
}

// MARK: - Sections
extension RecordPaymentView {
    private var amountSection: some View {
        Section {
            HStack {
                Text("Amount")
                Spacer()
                TextField(Decimal(0).formatted(currency: selectedCurrency), text: Binding(
                    get: { amountText },
                    set: { amountText = $0; amountEditedByHand = true }
                ))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.bold())
                .foregroundStyle(theme.success)
                .accessibilityLabel("Amount")
            }
            DatePicker("Date", selection: $date, displayedComponents: .date)
        } header: {
            Text("From \(student.name) (\(selectedCurrency.name))")
        }
        .listRowBackground(theme.surface)
    }

    private var methodSection: some View {
        Section("Method") {
            Picker("Paid with", selection: $methodID) {
                Text("Not recorded").tag(PersistentIdentifier?.none)
                ForEach(offeredMethods) { method in
                    Label(method.name, systemImage: method.systemImage)
                        .tag(Optional(method.persistentModelID))
                }
            }
            .pickerStyle(.menu)
        }
        .listRowBackground(theme.surface)
    }

    private var sessionsSection: some View {
        Section {
            if linkable.isEmpty {
                Text("No unpaid sessions. The payment is kept as credit.")
                    .font(.callout)
                    .foregroundStyle(theme.secondaryText)
            } else {
                let allocation = student.allocation(excluding: payment)
                ForEach(linkable) { record in
                    sessionRow(record, allocation: allocation)
                }
            }
        } header: {
            Text("For sessions")
        } footer: {
            if !linkable.isEmpty {
                Text("Optional. Without a choice the payment covers the oldest unpaid sessions first.")
            }
        }
        .listRowBackground(theme.surface)
    }

    private func sessionRow(_ record: Attendance, allocation: PaymentAllocation<PersistentIdentifier>) -> some View {
        let id = record.persistentModelID
        let isSelected = selectedSessionIDs.contains(id)
        let owed = max(record.agreedAmount - allocation.paid(for: id), 0)
        return Button {
            if isSelected { selectedSessionIDs.remove(id) } else { selectedSessionIDs.insert(id) }
            suggestAmount()
        } label: {
            LargeTextStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? theme.accent : theme.secondaryText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.session?.subject?.name ?? String(localized: "No subject"))
                        .foregroundStyle(theme.text)
                    Text(record.session?.date.formatted(date: .abbreviated, time: .omitted) ?? "")
                        .font(.caption)
                        .foregroundStyle(theme.secondaryText)
                }
                RowSpacer()
                Text(owed > 0 ? "Owes \(owed.formatted(currency: selectedCurrency))" : "Paid")
                    .font(.caption.bold())
                    .foregroundStyle(owed > 0 ? theme.danger : theme.success)
                    .wholeAmount()
                    .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var noteSection: some View {
        Section("Note") {
            TextField("Optional", text: $note, axis: .vertical)
                .lineLimit(1...4)
        }
        .listRowBackground(theme.surface)
    }

    private var deleteSection: some View {
        Section {
            Button("Delete Payment", role: .destructive) { isConfirmingDelete = true }
                .frame(maxWidth: .infinity)
        }
        .listRowBackground(theme.surface)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save)
                .disabled(amountText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

// MARK: - Logic
extension RecordPaymentView {
    /// Active methods, plus the payment's own method if it was archived since.
    private var offeredMethods: [PaymentMethod] {
        var offered = PaymentMethodList.active(methods)
        if let current = payment?.method, current.isArchived { offered.append(current) }
        return offered
    }

    private func fillForm() {
        // onAppear can run again (e.g. after a menu closes); never overwrite what was typed.
        guard !isFilled else { return }
        isFilled = true
        linkable = PaymentBook.linkableSessions(of: student, editing: payment)
        if let payment {
            amountText = Money.editingText(payment.amount)
            amountEditedByHand = true
            date = payment.date
            note = payment.note
            methodID = payment.method?.persistentModelID
            selectedSessionIDs = Set(payment.attendances.map(\.persistentModelID))
        } else {
            // The method this student used last, if still offered; otherwise the first one.
            let lastUsed = student.payments.max { $0.date < $1.date }?.method
            let active = PaymentMethodList.active(methods)
            methodID = (active.first { $0 === lastUsed } ?? active.first)?.persistentModelID
        }
    }

    /// Pre-fills what the chosen sessions still owe, until the user types an amount.
    private func suggestAmount() {
        guard !amountEditedByHand else { return }
        let chosen = linkable.filter { selectedSessionIDs.contains($0.persistentModelID) }
        let owed = PaymentBook.remaining(on: chosen, of: student, editing: payment)
        amountText = owed > 0 ? Money.editingText(owed) : ""
    }

    private func save() {
        guard let amount = Money.parse(amountText) else {
            errorMessage = String(localized: "Enter the amount as a number, for example 62.5.")
            return
        }
        let draft = PaymentBook.Draft(
            amount: amount,
            date: date,
            note: note,
            method: methods.first { $0.persistentModelID == methodID },
            sessions: linkable.filter { selectedSessionIDs.contains($0.persistentModelID) }
        )
        do {
            if let payment {
                try PaymentBook.update(payment, with: draft)
            } else {
                try PaymentBook.record(draft, for: student, in: modelContext)
            }
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch PaymentBook.Problem.amountNotPositive {
            errorMessage = String(localized: "The amount must be more than zero.")
        } catch PaymentBook.Problem.noStudent {
            errorMessage = String(localized: "This student is no longer in Loomy, so the payment wasn't saved.")
        } catch PaymentBook.Problem.sessionOfAnotherStudent {
            errorMessage = String(localized: "This payment and its sessions must belong to the same student.")
        } catch {
            errorMessage = Persistence.formFailureMessage
        }
    }

    private func deletePayment() {
        guard let payment else { return }
        requestDelete(payment)
        dismiss()
    }
}
