//
//  SettingsView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 25/04/2026.
//

import SwiftUI
import LocalAuthentication

struct SettingsView: View {
    @Environment(\.theme) private var theme
    // MARK: - Persistent Settings (AppStorage)
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils
    @AppStorage(ThemeSettings.paletteKey) private var palette = ThemePalette.default
    @AppStorage(ThemeSettings.appearanceKey) private var appearance = Appearance.system
    @AppStorage("isFaceIDEnabled") private var isFaceIDEnabled = false
    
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
                Section("Security") {
                    Toggle("Enable Face ID", isOn: $isFaceIDEnabled)
                        .onChange(of: isFaceIDEnabled) { oldValue, newValue in
                            // Logic goes here
                            if newValue == true {
                                verifyFaceIDToEnable()
                            }
                        }
                    
                    // View (Text) goes here, OUTSIDE the .onChange
                    if isFaceIDEnabled {
                        Text("App will require Face ID to unlock.")
                            .font(.caption2)
                            .foregroundStyle(theme.secondaryText)
                    }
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
    
    // The authentication function
    func verifyFaceIDToEnable() {
        let context = LAContext()
        var error: NSError?
        
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Authenticate to enable Face ID for Loomy") { success, _ in
                DispatchQueue.main.async {
                    if !success {
                        // If they cancel or fail, flip the toggle back off!
                        isFaceIDEnabled = false
                    }
                }
            }
        } else {
            // No Face ID available on device
            isFaceIDEnabled = false
        }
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
