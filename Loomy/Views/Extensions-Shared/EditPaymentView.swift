//
//  EditPaymentView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct EditPaymentView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    let attendance: Attendance
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // MARK: - State Properties
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @State private var tempHours: Double = 0
    @State private var priceText = ""
    @State private var paidText = ""
    /// True once the user typed a price; until then the price follows the hours.
    @State private var priceEditedByHand = false
    /// True once the user typed what was paid; until then the payments stay as they are.
    @State private var paidEditedByHand = false
    @State private var saveError: String?
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                sessionTimeSection
                    .listRowBackground(theme.surface)
                financialDetailsSection
                    .listRowBackground(theme.surface)
            }
            .applyLoomyTheme()
            .navigationTitle("Edit Info")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: setupInitialData)
            .toolbar { toolbarContent }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .closesWhenGone(attendance)
        .presentationDetents([.medium])
    }
}

// MARK: - Subviews
extension EditPaymentView {
    
    /// القسم الأول: تعديل وقت الحصة (يؤثر على السعر تلقائياً)
    private var sessionTimeSection: some View {
        Section("Session Time") {
            Stepper("Duration: \(tempHours.formatted(.number.precision(.fractionLength(0...1))))h",
                    value: $tempHours,
                    in: 0.5...10,
                    step: 0.5)
            .onChange(of: tempHours) { oldHours, newHours in
                // oldHours is 0 only when the form is first filled; the stored price must show then.
                guard oldHours > 0, !priceEditedByHand else { return }
                priceText = Money.editingText(SessionPayments.price(of: attendance, forHours: newHours))
            }
        }
    }
    
    /// القسم الثاني: التفاصيل المالية (المبلغ المتفق عليه والمدفوع)
    private var financialDetailsSection: some View {
        Section {
            HStack {
                Text("Paid")
                Spacer()
                TextField("Paid", text: Binding(get: { paidText }, set: { paidText = $0; paidEditedByHand = true }))
                    .accessibilityLabel("Paid")
                    .amountKeyboard()
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(theme.accent)
                    .disabled(!SessionPayments.canEditRecordedAmount(for: attendance))
            }
            HStack {
                Text("Price")
                Spacer()
                TextField("Amount", text: Binding(get: { priceText }, set: { priceText = $0; priceEditedByHand = true }))
                    .accessibilityLabel("Price")
                    .amountKeyboard()
                    .multilineTextAlignment(.trailing)
                    .bold()
            }
        } header: {
            Text("Financial Details (\(selectedCurrency.name))")
        } footer: {
            if !SessionPayments.canEditRecordedAmount(for: attendance) {
                Text("A payment for this session also covers other sessions, so it can't be changed here.")
            } else if paidByOtherPayments > 0 {
                Text("Includes \(paidByOtherPayments.formatted(currency: selectedCurrency)) from the student's other payments.")
            }
        }
    }
    
    /// أزرار التحكم (إلغاء وتأكيد)
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { saveChanges() }
        }
    }
}

// MARK: - Logic & Helpers
extension EditPaymentView {
    
    private var paidByOtherPayments: Decimal {
        SessionPayments.paidByOtherPayments(for: attendance, price: attendance.agreedAmount)
    }

    /// Fills the form from the stored values.
    private func setupInitialData() {
        tempHours = attendance.session?.hours ?? 1
        priceText = Money.editingText(attendance.agreedAmount)
        paidText = Money.editingText(SessionPayments.paidAmount(for: attendance))
        priceEditedByHand = false
        paidEditedByHand = false
    }

    /// Saves hours (re-pricing the other students), this student's price and what they paid.
    private func saveChanges() {
        guard let session = attendance.session else { return }
        guard let paid = paidText.isEmpty ? 0 : Money.parse(paidText), paid >= 0,
              let price = Money.parse(priceText), price >= 0 else {
            saveError = String(localized: "Enter amounts as numbers, for example 62.5.")
            return
        }
        // The other payments already cover this much, so only the rest is recorded for this session.
        let fromOthers = SessionPayments.paidByOtherPayments(for: attendance, price: price)
        if paidEditedByHand && paid < fromOthers {
            saveError = String(localized: "\(fromOthers.formatted(currency: selectedCurrency)) comes from the student's other payments. To change it, edit the payment on the student's page.")
            return
        }

        let previousHours = session.hours
        if tempHours != previousHours {
            session.hours = tempHours
            SessionPayments.repriceAttendances(of: session, previousHours: previousHours)
        }

        if priceEditedByHand {
            attendance.agreedAmount = Money.rounded(price)
            attendance.isCustomPrice = SessionPayments.isCustom(attendance.agreedAmount, standard: attendance.standardPrice)
        }
        if paidEditedByHand {
            SessionPayments.setRecordedAmount(paid - fromOthers, for: attendance, in: modelContext)
        }

        do {
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch {
            saveError = Persistence.formFailureMessage
        }
    }
}
