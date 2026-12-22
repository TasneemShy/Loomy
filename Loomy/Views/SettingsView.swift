//
//  SettingsView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 25/04/2026.
//

import SwiftData
import SwiftUI

/// A menu picker keeps the tint it was first drawn with, so a new accent has to make a new picker.
private struct MenuPickerID: Hashable {
    let name: String
    let accent: Color
}

struct SettingsView: View {
    @Environment(\.theme) private var theme
    // MARK: - Persistent Settings (AppStorage)
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @AppStorage(ThemeSettings.paletteKey) private var palette = ThemePalette.default
    @AppStorage(ThemeSettings.appearanceKey) private var appearance = Appearance.system
    @Environment(AppLock.self) private var appLock
    @Environment(\.modelContext) private var modelContext
    @Environment(SaveErrorReporter.self) private var saveErrors
    @ScaledMetric(relativeTo: .body) private var swatchSize: CGFloat = 22
    @State private var isConfirmingClear = false
    @State private var isConfirmingClearAgain = false
    @State private var isShowingBackup = false
    @State private var clearedNotice = false
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                // 1. قسم التخصيص (Preferences)
                Section("Preferences") {
                    Picker("Currency", selection: $selectedCurrency) {
                        // Loops through all your enum cases automatically
                        ForEach(Currency.allCases, id: \.self) { currency in
                            Text(currency.pickerLabel).tag(currency)
                        }
                    }
                    .id(MenuPickerID(name: "currency", accent: theme.accent))
                    
                    NavigationLink {
                        PaymentMethodsView()
                    } label: {
                        Text("Payment Methods")
                    }

                    NavigationLink {
                        ThemePickerView()
                    } label: {
                        LabeledContent("Theme") {
                            HStack(spacing: 8) {
                                ThemeSwatch(palette: palette)
                                    .frame(width: swatchSize, height: swatchSize)
                                Text(palette.name)
                            }
                            .foregroundStyle(theme.text)
                        }
                    }

                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { appearance in
                            Text(appearance.name).tag(appearance)
                        }
                    }
                    .id(MenuPickerID(name: "appearance", accent: theme.accent))
                }
                .listRowBackground(theme.surface)
                
                // 2. قسم الأمان (Security)
                Section {
                    Toggle(isOn: Binding(
                        get: { appLock.isEnabled || appLock.isTurningOn },
                        set: { enabled in Task { await appLock.setEnabled(enabled) } }
                    )) {
                        HStack {
                            Text("App Lock")
                            if appLock.isTurningOn {
                                ProgressView()
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .disabled(appLock.isAuthenticating)
                    .accessibilityValue(appLock.isTurningOn ? Text("Checking it's you") : Text(appLock.isEnabled ? "On" : "Off"))
                    if let message = appLock.settingsMessage {
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(theme.danger)
                    }
                } header: {
                    Text("Security")
                } footer: {
                    if appLock.biometry == .none {
                        Text("Asks for your passcode when Loomy opens and each time you come back to it.")
                    } else {
                        Text("Asks for \(appLock.unlockMethodName) or your passcode when Loomy opens and each time you come back to it.")
                    }
                }
                .onChange(of: appLock.settingsMessage) { _, message in
                    if let message { AccessibilityNotification.Announcement(message).post() }
                }
                .onChange(of: appLock.isEnabled) { _, enabled in
                    AccessibilityNotification.Announcement(enabled ? String(localized: "App Lock on") : String(localized: "App Lock off")).post()
                }
                .listRowBackground(theme.surface)
                
                // 3. قسم البيانات (Data Management)
                Section("Data Management") {
                    NavigationLink {
                        BackupView()
                    } label: {
                        Label("Backup & Export", systemImage: "externaldrive")
                    }
                    
                    Button(role: .destructive) {
                        isConfirmingClear = true
                    } label: {
                        Label("Clear All Data", systemImage: "trash")
                            .foregroundStyle(theme.danger) // the app-wide text color would hide the destructive red
                    }
                    .accessibilityHint("Deletes all students, subjects, sessions and payments after asking twice")
                }
                .listRowBackground(theme.surface)
                // First ask: offers a backup before anything is deleted.
                .confirmationDialog("Delete all students, subjects, sessions and payments?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
                    Button("Save a Backup First") { isShowingBackup = true }
                    Button("Delete Everything", role: .destructive) { isConfirmingClearAgain = true }
                } message: {
                    Text("This can't be undone. Your payment methods and settings stay.")
                }
                // Second ask, so one slip can't wipe a year of records.
                .alert("Delete everything for good?", isPresented: $isConfirmingClearAgain) {
                    Button("Delete", role: .destructive) { clearAllData() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("All students, subjects, sessions and payments will be gone from Loomy.")
                }
                .alert("All data deleted", isPresented: $clearedNotice) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Loomy is empty and ready for new students. To bring data back, use Restore from Backup.")
                }
                
                // 4. معلومات عن التطبيق (About)
                Section {
                    HStack {
                        Text("App Version")
                        Spacer()
                        Text(Self.appVersion).foregroundStyle(theme.secondaryText)
                    }
                } header: {
                    Text("About Loomy")
                } footer: {
                    Text("Designed with ☕️ for Top Tutors.")
                }
                .listRowBackground(theme.surface)
            }
            .startsAtTop(in: .settings)
            .navigationTitle("Settings")
            .readableWidth()
            .toolbarTitleDisplayMode(.inlineLarge)
            .navigationDestination(isPresented: $isShowingBackup) { BackupView() }
            .applyLoomyTheme()
        }
    }
}

extension SettingsView {
    /// "1.0 (3)" from the build settings, so Settings never shows a stale hand-typed version.
    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    private func clearAllData() {
        do {
            try modelContext.clearAllRecords()
            clearedNotice = true
        } catch {
            saveErrors.report(String(localized: "Couldn't delete your data. Nothing was changed. Try again, and restart Loomy if it keeps happening."))
        }
    }
}

/// The list of themes. A page of our own, because the one a navigation-link picker makes ignores the theme.
private struct ThemePickerView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @AppStorage(ThemeSettings.paletteKey) private var palette = ThemePalette.default
    @ScaledMetric(relativeTo: .body) private var swatchSize: CGFloat = 22

    var body: some View {
        List {
            Picker("Theme", selection: $palette) {
                ForEach(ThemePalette.allCases) { palette in
                    Label {
                        Text(palette.name)
                    } icon: {
                        ThemeSwatch(palette: palette)
                            .frame(width: swatchSize, height: swatchSize)
                    }
                    .tag(palette)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            .listRowBackground(theme.surface)
        }
        .navigationTitle("Theme")
        .readableWidth()
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: palette) { dismiss() }
        .applyLoomyTheme()
    }
}

/// A small preview of a palette's accent on its surface, in the current appearance.
private struct ThemeSwatch: View {
    let palette: ThemePalette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let colors = ThemeTokens(palette: palette, colorScheme: colorScheme)
        Circle()
            .fill(colors.accent)
            .overlay(Circle().strokeBorder(colors.surface, lineWidth: 3))
            .overlay(Circle().strokeBorder(colors.secondaryText.opacity(0.4), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}
