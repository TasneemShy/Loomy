//
//  LoomyApp.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import SwiftUI
import SwiftData

@main
struct LoomyApp: App {
    @AppStorage("appTheme") private var appTheme = "System"
    
    // Check the settings
    @AppStorage("isFaceIDEnabled") private var isFaceIDEnabled = false
    // Temporary state to track if the current session is unlocked
    @State private var isSessionUnlocked = false
    
    // تحويل النص (String) لنوع بيفهمه النظام
    // تحويل النص (String) لنوع بيفهمه النظام
        private func getColorScheme() -> ColorScheme? {
            switch appTheme {
            // 1. كل الثيمات الغامقة
            case "Dark", "Berry", "Sunset", "Earth", "Slate", "Noir":
                return .dark
                
            // 2. كل الثيمات الفاتحة
            case "Light", "Nature", "Oceanic", "Creamy", "Frost", "Misty", "Naval", "Spring", "Midnight":
                return .light
                
            // 3. الافتراضي
            default:
                return nil // System (بيلحق إعدادات الجهاز)
            }
        }
   
    
    /// Opened once at launch and migrates older stores. If that fails, an error screen is shown instead of crashing; the data stays on disk.
    private let container: Result<ModelContainer, Error> = Result { try LoomyStore.makeContainer() }

    var body: some Scene {
        WindowGroup {
            switch container {
            case .failure(let error):
                StoreErrorView(error: error)
            case .success(let container):
                Group {
                    if isFaceIDEnabled && !isSessionUnlocked {
                        LockScreenView(isUnlocked: $isSessionUnlocked)
                    } else {
                        ContentView()
                            .preferredColorScheme(getColorScheme())
                    }
                }
                .modelContainer(container)
            }
        }
    }
}

private struct StoreErrorView: View {
    let error: Error

    var body: some View {
        ContentUnavailableView {
            Label("Couldn't open your data", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Your students and sessions are still saved on this iPhone. Update Loomy or restart the app, and contact the developer if this keeps happening.\n\n\(error.localizedDescription)")
        }
    }
}

