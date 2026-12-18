//
//  SubjectDetailView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

struct SubjectDetailView: View {
    @Environment(\.theme) private var theme
    // MARK: - Dependencies
    @Bindable var subject: Subject
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils

    // MARK: - Main Body
    var body: some View {
        Form {
            subjectInfoSection
            offlineRatesSection
            onlineRatesSection
        }
        .navigationTitle("Edit Subject")
        // Edits here are made in place; save them when leaving instead of trusting autosave (R3.4).
        .onDisappear {
            saveErrors.saveEdits(modelContext, failure: String(localized: "Couldn't save your changes to the subject."))
        }
        .applyLoomyTheme()
    }
}

// MARK: - Subviews
extension SubjectDetailView {
    /// القسم الأول: معلومات المادة الأساسية
    private var subjectInfoSection: some View {
        Section("Subject Info") {
            TextField("Name", text: $subject.name)
                .textInputAutocapitalization(.words)
            
            Toggle("University Level", isOn: $subject.isUniversity)
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثاني: تعديل أسعار الوجاهي (Offline)
    private var offlineRatesSection: some View {
        Section("In-Person Rates (\(selectedCurrency.rawValue))") {
            rateRow(label: "Solo:", value: $subject.offlineSoloRate)
            rateRow(label: "Group:", value: $subject.offlineGroupRate)
        }.listRowBackground(theme.surface)
    }
    
    /// القسم الثالث: تعديل أسعار الأونلاين (Online)
    private var onlineRatesSection: some View {
        Section("Online Rates (\(selectedCurrency.rawValue))") {
            rateRow(label: "Solo:", value: $subject.onlineSoloRate)
            rateRow(label: "Group:", value: $subject.onlineGroupRate)
        }.listRowBackground(theme.surface)
    }
    
    /// مكون سطر السعر الموحد (للحفاظ على التناسق البصري)
    private func rateRow(label: String, value: Binding<Double>) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(theme.secondaryText)
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
}
