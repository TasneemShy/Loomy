//
//  BackupView.swift
//  Loomy
//
//  Settings › Backup & Export (R3.2, R3.3).
//

import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @AppStorage("selectedCurrency") private var selectedCurrency: Currency = .ils

    @State private var backupToSave: BackupDocument?
    @State private var isChoosingBackup = false
    @State private var backupToRestore: LoomyBackup?
    @State private var spreadsheets: CSVExport?
    @State private var spreadsheetsFailed = false
    @State private var notice: Notice?

    private struct Notice: Identifiable {
        let id = UUID()
        var title: String
        var message: String
    }

    var body: some View {
        Form {
            backupSection
            spreadsheetsSection
        }
        .navigationTitle("Backup & Export")
        .readableWidth()
        .navigationBarTitleDisplayMode(.inline)
        .task { makeSpreadsheets() }
        .fileExporter(
            isPresented: Binding(get: { backupToSave != nil }, set: { if !$0 { backupToSave = nil } }),
            document: backupToSave,
            contentType: .json,
            defaultFilename: LoomyBackup.fileName(for: .now)
        ) { result in
            backupToSave = nil
            switch result {
            case .success:
                notice = Notice(title: String(localized: "Backup saved"),
                                message: String(localized: "Keep it somewhere safe, like iCloud Drive. To bring it back, use Restore from Backup."))
            case .failure(let error):
                if !Self.isCancel(error) {
                    notice = Notice(title: String(localized: "Couldn't save the backup"),
                                    message: String(localized: "Choose another place to save it and try again."))
                }
            }
        }
        .fileImporter(isPresented: $isChoosingBackup, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): open(url)
            case .failure(let error):
                if !Self.isCancel(error) {
                    notice = Notice(title: String(localized: "Couldn't open the file"), message: String(localized: "Try again, or choose another file."))
                }
            }
        }
        .confirmationDialog("Replace all data with this backup?", isPresented: Binding(
            get: { backupToRestore != nil }, set: { if !$0 { backupToRestore = nil } }
        ), titleVisibility: .visible, presenting: backupToRestore) { backup in
            Button("Replace All Data", role: .destructive) { restore(backup) }
        } message: { backup in
            let summary = backup.summary
            Text("This backup is from \(summary.createdAt.formatted(.gregorian(date: .long, time: .shortened))) and has \(summary.students) students, \(summary.sessions) sessions and \(summary.payments) payments. Everything in Loomy now will be replaced, and this can't be undone. Save a backup first if you might need your current data.")
        }
        .alert(item: $notice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message))
        }
        .applyLoomyTheme()
    }

    // MARK: - Sections

    private var backupSection: some View {
        Section {
            Button {
                saveBackup()
            } label: {
                Label("Save a Backup", systemImage: "externaldrive.badge.plus")
            }
            Button {
                isChoosingBackup = true
            } label: {
                Label("Restore from Backup", systemImage: "clock.arrow.circlepath")
            }
        } header: {
            Text("Backup")
        } footer: {
            Text("A backup is one file with all your students, subjects, sessions and payments. Save it to iCloud Drive or another place in Files. Restoring replaces everything in Loomy with the backup.")
        }
        .listRowBackground(theme.surface)
    }

    private var spreadsheetsSection: some View {
        Section {
            if let spreadsheets {
                let day = CSV.day(.now)
                shareRow(CSVFile(name: String(localized: "Loomy Students \(day)"), data: spreadsheets.students),
                         title: String(localized: "Students"), icon: "person.2")
                shareRow(CSVFile(name: String(localized: "Loomy Sessions \(day)"), data: spreadsheets.sessions),
                         title: String(localized: "Sessions"), icon: "calendar")
                shareRow(CSVFile(name: String(localized: "Loomy Payments \(day)"), data: spreadsheets.payments),
                         title: String(localized: "Payments"), icon: "banknote")
            } else if spreadsheetsFailed {
                Text("Loomy couldn't read your data to make the spreadsheets. Restart Loomy and try again.")
                    .foregroundStyle(theme.danger)
            } else {
                ProgressView()
            }
        } header: {
            Text("Spreadsheets (CSV)")
        } footer: {
            Text("Open in Numbers, Excel or Google Sheets. Amounts are in \(selectedCurrency.name). To send one student's statement as a PDF, open the student and tap the share button.")
        }
        .listRowBackground(theme.surface)
    }

    private func shareRow(_ file: CSVFile, title: String, icon: String) -> some View {
        ShareLink(item: file, preview: SharePreview(file.name + ".csv")) {
            Label(title, systemImage: icon)
        }
        .accessibilityLabel(Text("Share \(title) spreadsheet"))
    }

    // MARK: - Actions

    private func makeSpreadsheets() {
        do {
            spreadsheets = try CSVExport(context: modelContext, currency: selectedCurrency)
            spreadsheetsFailed = false
        } catch {
            spreadsheetsFailed = true
        }
    }

    private func saveBackup() {
        do {
            backupToSave = BackupDocument(data: try LoomyBackup.make(from: modelContext).encoded())
        } catch {
            notice = Notice(title: String(localized: "Couldn't make a backup"),
                            message: String(localized: "Loomy couldn't read your data. Restart Loomy and try again."))
        }
    }

    /// Reads and checks the chosen file; nothing changes until the user confirms.
    private func open(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            backupToRestore = try LoomyBackup.decode(data)
        } catch LoomyBackup.Problem.tooNew {
            notice = Notice(title: String(localized: "Update Loomy first"),
                            message: String(localized: "This backup was made by a newer version of Loomy. Update Loomy from the App Store, then try again."))
        } catch LoomyBackup.Problem.damaged {
            notice = Notice(title: String(localized: "This backup is damaged"),
                            message: String(localized: "Some of its records don't fit together, so Loomy won't restore it. Nothing was changed. Try another backup."))
        } catch is LoomyBackup.Problem {
            notice = Notice(title: String(localized: "Not a Loomy backup"),
                            message: String(localized: "Choose a file made with Save a Backup."))
        } catch {
            notice = Notice(title: String(localized: "Couldn't open the file"),
                            message: String(localized: "Try again, or choose another file."))
        }
    }

    private func restore(_ backup: LoomyBackup) {
        do {
            try backup.restore(into: modelContext)
            makeSpreadsheets()
            let summary = backup.summary
            notice = Notice(title: String(localized: "Backup restored"),
                            message: String(localized: "Loomy now has \(summary.students) students, \(summary.sessions) sessions and \(summary.payments) payments from the backup."))
        } catch {
            notice = Notice(title: String(localized: "Couldn't restore the backup"),
                            message: String(localized: "Nothing was changed. Try again, and restart Loomy if it keeps happening."))
        }
    }

    private static func isCancel(_ error: Error) -> Bool {
        (error as? CocoaError)?.code == .userCancelled
    }
}
