//
//  Persistence.swift
//  Loomy
//
//  Saving that never fails silently (R3.4, design D3). Views call these instead of `try?` or autosave.
//

import Observation
import SwiftData
import SwiftUI

/// What saving needs from a context; `ModelContext` already has it. Lets tests make saving fail.
protocol SavingContext: AnyObject {
    var hasChanges: Bool { get }
    func save() throws
    func rollback()
}

extension ModelContext: SavingContext {}

enum Persistence {
    /// Saves one whole action (a new student, a payment, a delete). If saving fails, every unsaved change
    /// is undone before the error is thrown, so nothing half-done stays in memory for autosave to write
    /// later, and trying again cannot create a second copy.
    static func saveAction(_ context: some SavingContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// For forms, which stay open with what was typed.
    static var formFailureMessage: String {
        String(localized: "Loomy couldn't save this. Nothing was changed, so you can try again. If it keeps happening, restart Loomy.")
    }
}

/// Shows save failures that happen outside a form (a swipe delete, leaving an edit screen,
/// going to the background) in one alert at the root of the app.
@Observable
final class SaveErrorReporter {
    private(set) var message: String?

    /// Saves one whole action; on failure it is undone and reported. Returns whether it was saved.
    @discardableResult
    func saveAction(_ context: some SavingContext, failure: String) -> Bool {
        do {
            try Persistence.saveAction(context)
            return true
        } catch {
            report(failure + " " + String(localized: "Nothing was changed. Try again, and restart Loomy if it keeps happening."))
            return false
        }
    }

    /// Saves edits made in place on a detail screen. On failure they stay on screen and are tried again
    /// with the next save, so nothing typed is thrown away. Returns whether everything is saved.
    @discardableResult
    func saveEdits(_ context: some SavingContext, failure: String) -> Bool {
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            report(failure + " " + String(localized: "Your changes are still on screen; Loomy will try again. Restart Loomy if this keeps happening."))
            return false
        }
    }

    func dismiss() {
        message = nil
    }

    /// Shows a failure that was already handled (rolled back) elsewhere.
    func report(_ text: String) {
        message = text
    }
}

extension View {
    /// The one alert for `SaveErrorReporter`; put it at the root of the app.
    func saveErrorAlert(_ reporter: SaveErrorReporter) -> some View {
        alert("Couldn't save", isPresented: Binding(get: { reporter.message != nil }, set: { if !$0 { reporter.dismiss() } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(reporter.message ?? "")
        }
    }
}
