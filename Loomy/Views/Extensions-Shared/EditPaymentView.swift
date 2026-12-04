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
            .onAppear(perform: setupInitialData)
            .toolbar { toolbarContent }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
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
            .onChange(of: tempHours) {
                if !priceEditedByHand {
                    priceText = Money.editingText(price(forHours: tempHours))
                }
            }
        }
    }
    
    /// القسم الثاني: التفاصيل المالية (المبلغ المتفق عليه والمدفوع)
    private var financialDetailsSection: some View {
        Section {
            HStack {
                Text("Paid")
                Spacer()
                TextField("Paid", text: $paidText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(theme.accent)
                    .disabled(!SessionPayments.canEditRecordedAmount(for: attendance))
            }
            HStack {
                Text("Price")
                Spacer()
                TextField("Amount", text: Binding(get: { priceText }, set: { priceText = $0; priceEditedByHand = true }))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .bold()
            }
        } header: {
            Text("Financial Details (\(selectedCurrency.name))")
        } footer: {
            if !SessionPayments.canEditRecordedAmount(for: attendance) {
                Text("A payment for this session also covers other sessions, so it can't be changed here.")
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
    
    /// Fills the form from the stored values.
    private func setupInitialData() {
        tempHours = attendance.session?.hours ?? 1
        priceText = Money.editingText(attendance.agreedAmount)
        paidText = Money.editingText(SessionPayments.recordedAmount(for: attendance))
        priceEditedByHand = false
    }

    /// The price this student would pay for `hours`: custom prices keep their own hourly rate,
    /// standard ones follow the subject's rates.
    private func price(forHours hours: Double) -> Decimal {
        let currentHours = attendance.session?.hours ?? hours
        guard !attendance.isCustomPrice, let session = attendance.session, let subject = session.subject else {
            return PricingCalculator.rescaledCustomPrice(attendance.agreedAmount, fromHours: currentHours, toHours: hours)
        }
        return PricingCalculator.sessionPrice(
            for: subject.rates, isOnline: session.isOnline, studentCount: session.attendanceRecords.count, hours: hours
        )
    }

    /// Saves hours (re-pricing the other students), this student's price and what they paid.
    private func saveChanges() {
        guard let session = attendance.session else { return }
        guard let paid = paidText.isEmpty ? 0 : Money.parse(paidText), paid >= 0,
              let price = Money.parse(priceText), price >= 0 else {
            saveError = String(localized: "Enter amounts as numbers, for example 62.5.")
            return
        }

        let previousHours = session.hours
        if tempHours != previousHours {
            session.hours = tempHours
            SessionPayments.repriceAttendances(of: session, previousHours: previousHours)
        }

        if priceEditedByHand {
            attendance.agreedAmount = Money.rounded(price)
            attendance.isCustomPrice = attendance.standardPrice != attendance.agreedAmount
        }
        SessionPayments.setRecordedAmount(paid, for: attendance, in: modelContext)

        do {
            try modelContext.save()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
