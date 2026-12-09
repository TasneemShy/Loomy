//
//  SettingsView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 25/04/2026.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme
    // MARK: - Persistent Settings (AppStorage)
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @AppStorage(ThemeSettings.paletteKey) private var palette = ThemePalette.default
    @AppStorage(ThemeSettings.appearanceKey) private var appearance = Appearance.system
    @Environment(AppLock.self) private var appLock
    
    // MARK: - Main Body
    var body: some View {
        NavigationStack {
            Form {
                // 1. قسم التخصيص (Preferences)
                Section("Preferences") {
                    Picker("Currency", selection: $selectedCurrency) {
                        // Loops through all your enum cases automatically
                        ForEach(Currency.allCases, id: \.self) { currency in
                            Text("\(currency.rawValue) (\(currency.name))").tag(currency)
                        }
                    }
                    
                    NavigationLink {
                        PaymentMethodsView()
                    } label: {
                        Text("Payment Methods")
                    }

                    Picker("Theme", selection: $palette) {
                        ForEach(ThemePalette.allCases) { palette in
                            Label {
                                Text(palette.name)
                            } icon: {
                                ThemeSwatch(palette: palette)
                            }
                            .tag(palette)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { appearance in
                            Text(appearance.name).tag(appearance)
                        }
                    }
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
                        Text("Asks for your iPhone passcode when Loomy opens and each time you come back to it.")
                    } else {
                        Text("Asks for \(appLock.unlockMethodName) or your iPhone passcode when Loomy opens and each time you come back to it.")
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
                    Button(action: exportBackup) {
                        Label("Export Data Backup", systemImage: "square.and.arrow.up")
                    }
                    
                    Button(role: .destructive, action: { /* اتركها فارغة للحماية */ }) {
                        Label("Clear All Data", systemImage: "trash")
                    }
                }
                .listRowBackground(theme.surface)
                
                // 4. معلومات عن التطبيق (About)
                Section {
                    HStack {
                        Text("App Version")
                        Spacer()
                        Text("1.0.0").foregroundStyle(theme.secondaryText)
                    }
                } header: {
                    Text("About Loomy")
                } footer: {
                    Text("Designed with ☕️ for Top Tutors.")
                }
                .listRowBackground(theme.surface)
            }
            .navigationTitle("Settings")
            .applyLoomyTheme()
        }
    }
    
    // MARK: - Logic
    func exportBackup() {
        // هنا رح نبرمج لاحقاً كيف نطلع ملف JSON فيه كل البيانات
        print("Exporting backup...")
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
