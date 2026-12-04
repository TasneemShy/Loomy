//
//  LoomyStore.swift
//  Loomy
//

import Foundation
import SwiftData

enum LoomyStore {
    static var schema: Schema {
        Schema(versionedSchema: LoomySchemaV2.self)
    }

    /// The app's container, migrated to the latest schema.
    /// `url` nil uses SwiftData's default store location, the same one every earlier version used.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            configuration = ModelConfiguration(schema: schema, url: url)
        } else {
            configuration = ModelConfiguration(schema: schema)
        }
        return try ModelContainer(for: schema, migrationPlan: LoomyMigrationPlan.self, configurations: configuration)
    }
}
