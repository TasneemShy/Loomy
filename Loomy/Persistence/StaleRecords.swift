//
//  StaleRecords.swift
//  Loomy
//
//  Closing pages whose record was removed from under them: Restore, Clear All Data,
//  or a delete made in another tab.
//

import SwiftData
import SwiftUI

extension PersistentModel {
    /// True once this record was deleted. A page still showing it would show wrong amounts,
    /// and anything recorded there would be lost.
    var isGone: Bool {
        modelContext == nil || isDeleted
    }
}

extension View {
    /// Put on a page or sheet about one record: it closes once that record is gone.
    func closesWhenGone(_ record: some PersistentModel) -> some View {
        modifier(ClosesWhenGone(record: record))
    }
}

private struct ClosesWhenGone<Record: PersistentModel>: ViewModifier {
    let record: Record
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            // Right after the delete is saved, so the stale page is not seen when its tab comes back.
            .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in closeIfGone() }
            .onAppear(perform: closeIfGone)
    }

    private func closeIfGone() {
        if record.isGone { dismiss() }
    }
}
