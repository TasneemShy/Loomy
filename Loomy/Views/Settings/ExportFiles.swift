//
//  ExportFiles.swift
//  Loomy
//
//  The files Loomy hands to the share sheet and the Files app.
//

import SwiftUI
import UniformTypeIdentifiers

/// Writes `data` to a temporary file with a readable name, so it arrives as "Loomy Students 2026-12-10.csv"
/// rather than a random name.
nonisolated private func temporaryFile(named name: String, data: Data) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(name)
    try data.write(to: url, options: .atomic)
    return url
}

/// A spreadsheet ready to share.
nonisolated struct CSVFile: Transferable {
    var name: String
    var data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            SentTransferredFile(try temporaryFile(named: file.name + ".csv", data: file.data))
        }
    }
}

/// A student's statement; the PDF is drawn only when it is actually shared.
nonisolated struct StatementFile: Transferable {
    var statement: Statement

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { file in
            let data = await MainActor.run { file.statement.pdf() }
            return SentTransferredFile(try temporaryFile(named: file.statement.fileName + ".pdf", data: data))
        }
    }
}

/// A backup for `fileExporter`. Loomy only writes these; reading goes through `LoomyBackup.decode`.
nonisolated struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
