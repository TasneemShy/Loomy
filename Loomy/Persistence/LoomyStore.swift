//
//  LoomyStore.swift
//  Loomy
//

import Foundation
import SwiftData

enum LoomyStore {
    static var schema: Schema {
        Schema(versionedSchema: LoomySchemaV3.self)
    }

    /// The app's container, migrated to the latest schema, with the default payment methods in place.
    /// `url` nil uses SwiftData's default store location, the same one every earlier version used.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil, seedDefaults: Bool = true) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            configuration = ModelConfiguration(schema: schema, url: url)
        } else {
            configuration = ModelConfiguration(schema: schema)
        }
        let container = try ModelContainer(for: schema, migrationPlan: LoomyMigrationPlan.self, configurations: configuration)
        if seedDefaults {
            try PaymentMethodDefaults.seedIfNeeded(in: ModelContext(container))
        }
        return container
    }
}
