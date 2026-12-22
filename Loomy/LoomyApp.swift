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
    @Environment(\.scenePhase) private var scenePhase
    @State private var appLock = AppLock()
    @State private var lockWindow = LockWindow()
    @State private var saveErrors = SaveErrorReporter()

    init() {
        ThemeSettings.migrateLegacyTheme(in: .standard)
    }

    /// Opened once at launch and migrates older stores. If that fails, an error screen is shown instead of crashing; the data stays on disk.
    private let container: Result<ModelContainer, Error> = Result { try LoomyStore.makeContainer() }

    var body: some Scene {
        WindowGroup {
            switch container {
            case .failure(let error):
                StoreErrorView(error: error)
                    .loomyThemeRoot()
            case .success(let container):
                ContentView()
                    .accessibilityHidden(appLock.hidesContent)
                    // Fallback for when the lock window could not be made (see LockWindow).
                    .overlay {
                        if !lockWindow.isShowing { LockLayer(lock: appLock) }
                    }
                    .environment(appLock)
                    .environment(saveErrors)
                    .saveErrorAlert(saveErrors)
                    .loomyThemeRoot()
                    .environment(\.calendar, .gregorianMonths) // for the date pickers
                    .modelContainer(container)
                    .onChange(of: appLock.hidesContent, initial: true) {
                        lockWindow.update(for: appLock)
                    }
                    .onChange(of: appLock.isLocked) {
                        lockWindow.update(for: appLock)
                    }
                    .onChange(of: scenePhase, initial: true) { _, phase in
                        switch phase {
                        case .background:
                            appLock.sceneDidEnterBackground()
                            // Autosave fails silently; save here so a failure is shown on return.
                            saveErrors.saveEdits(container.mainContext, failure: String(localized: "Loomy couldn't save your latest changes."))
                        case .inactive: appLock.sceneDidResignActive()
                        case .active: appLock.sceneDidBecomeActive()
                        @unknown default: break
                        }
                    }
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
            Text("Your students and sessions are still saved on this device. Update Loomy or restart the app, and contact the developer if this keeps happening.\n\n\(error.localizedDescription)")
        }
    }
}

