//
//  LoomyMigrationPlan.swift
//  Loomy
//

import Foundation
import SwiftData

enum LoomyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [LoomySchemaV1.self, LoomySchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [v1ToV2]
    }

    /// V1 had no inverse for `Session.subject`, so deleting a subject left its sessions pointing at a row
    /// that no longer exists. V2 adds the inverse. The references are cleared before the schema changes:
    /// in V2, clearing one makes SwiftData update the deleted subject's inverse, which traps.
    static let v1ToV2 = MigrationStage.custom(
        fromVersion: LoomySchemaV1.self,
        toVersion: LoomySchemaV2.self,
        willMigrate: { context in
            try SubjectReferenceRepair.clearDanglingSubjects(in: context)
        },
        didMigrate: nil
    )
}

enum SubjectReferenceRepair {
    /// Sets `subject` to nil on every V1 session whose subject has been deleted. Returns how many were fixed.
    /// Only identifiers are compared: reading any property of a deleted subject traps inside SwiftData.
    @discardableResult
    static func clearDanglingSubjects(in context: ModelContext) throws -> Int {
        let existing = Set(try context.fetch(FetchDescriptor<LoomySchemaV1.Subject>()).map(\.persistentModelID))
        var repaired = 0
        for session in try context.fetch(FetchDescriptor<LoomySchemaV1.Session>()) {
            if let id = session.subject?.persistentModelID, !existing.contains(id) {
                session.subject = nil
                repaired += 1
            }
        }
        if repaired > 0 {
            try context.save()
        }
        return repaired
    }
}
