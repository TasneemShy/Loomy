---
name: swiftdata-migration
description: How to change a Loomy SwiftData @Model safely - VersionedSchema, SchemaMigrationPlan, custom stages that move data, and the migration test. Use before adding, removing, renaming or retyping any stored property or relationship in Loomy/Models.
---

# SwiftData migration in Loomy

Users' data exists only on their phone. A broken migration loses it for good, so every stored-property change is versioned and tested.

## Steps

Current state: `LoomySchemaV1`, `LoomySchemaV2`, `LoomySchemaV3Staging` and `LoomySchemaV3` (frozen) and `LoomySchemaV4` (current) in
`Loomy/Persistence/Schemas/`, `LoomyMigrationPlan` and `LoomyStore.makeContainer` in `Loomy/Persistence/`, tests in `LoomyTests/Migration/`.
The next change adds `LoomySchemaV5`: copy V4 to V5, freeze V4 (no more edits), point the typealiases in `Loomy/Models` at V5.
V2 → V3 is the worked example of moving data between properties (step 5): a staging schema plus a lightweight stage.
Inside a stage, refer to version types explicitly (`LoomySchemaV2.Session`), never the typealiases, which move with each version.

1. **Freeze the current schema** (done for V1; the pattern for every later version) in `Loomy/Persistence/Schemas/LoomySchemaV<n>.swift`:
   ```swift
   enum LoomySchemaV1: VersionedSchema {
       static let versionIdentifier = Schema.Version(1, 0, 0)
       static var models: [any PersistentModel.Type] { [Student.self, Subject.self, Session.self, Attendance.self] }
       @Model final class Student { ... }   // exact copy of today's stored properties and relationships
       // ...
   }
   ```
   App code uses typealiases to the latest version (`typealias Student = LoomySchemaV2.Student`).
2. **Add the next version** (`LoomySchemaV2`) with the new models/properties.
3. **Plan**:
   ```swift
   enum LoomyMigrationPlan: SchemaMigrationPlan {
       static var schemas: [any VersionedSchema.Type] { [LoomySchemaV1.self, LoomySchemaV2.self] }
       static var stages: [MigrationStage] { [v1ToV2] }
       static let v1ToV2 = MigrationStage.custom(fromVersion: LoomySchemaV1.self, toVersion: LoomySchemaV2.self,
                                                 willMigrate: nil, didMigrate: { context in /* move data */ try context.save() })
   }
   ```
   Use `.lightweight` only for additive changes with defaults (new optional property, new model).
4. **Container**: `LoomyStore.makeContainer()` builds it from the latest schema and the plan; bump `LoomyStore.schema` to the new version. Handle a thrown error with a visible recovery screen, never `fatalError` on a user's data.
5. **Moving data between properties** (e.g. `amountPaid` → `Payment` rows): keep the old property in V2 (marked deprecated), create the new rows in `didMigrate`, and drop the old property in a later lightweight V3. `willMigrate` sees only the old types, `didMigrate` only the new ones.

## Test (required)

In `LoomyTests/Migration/`: create an on-disk store at a temp URL with the V1 schema, insert representative data (solo, group, partial, overpaid, no subject), close it, reopen with the plan and the latest schema, then `#expect` the invariants. For payments: each student's balance and the totals of paid and agreed are unchanged. Delete the temp store at the end.

## Never

- Change a stored property without a new schema version.
- Edit a frozen `LoomySchemaV<n>` after it has shipped.
- Delete user data to "fix" a failed migration.
