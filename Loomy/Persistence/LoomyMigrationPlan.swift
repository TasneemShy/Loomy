//
//  LoomyMigrationPlan.swift
//  Loomy
//

import Foundation
import SwiftData

enum LoomyMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [LoomySchemaV1.self, LoomySchemaV2.self, LoomySchemaV3Staging.self, LoomySchemaV3.self, LoomySchemaV4.self]
    }

    static var stages: [MigrationStage] {
        [v1ToV2, v2ToV3Staging, v3StagingToV3, v3ToV4]
    }

    /// Adds Payment and PaymentMethod and the Decimal `agreedAmount`, keeping the V2 money fields for one step,
    /// then turns every paid amount into a Payment linked to its session.
    static let v2ToV3Staging = MigrationStage.custom(
        fromVersion: LoomySchemaV2.self,
        toVersion: LoomySchemaV3Staging.self,
        willMigrate: nil,
        didMigrate: { context in
            try PaymentMigration.moveAmountsToPayments(in: context)
        }
    )

    /// Drops the V2 money fields once their values live in `agreedAmount` and Payment rows.
    static let v3StagingToV3 = MigrationStage.lightweight(
        fromVersion: LoomySchemaV3Staging.self,
        toVersion: LoomySchemaV3.self
    )

    /// Adds the student's usual subject and own price, both empty.
    static let v3ToV4 = MigrationStage.lightweight(fromVersion: LoomySchemaV3.self, toVersion: LoomySchemaV4.self)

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

enum PaymentMigration {
    /// For every V2 attendance: copy the price into `agreedAmount` (Decimal), mark prices that differ from the
    /// subject's default as custom, and turn `amountPaid` into a Payment for that session.
    /// The method is left unrecorded: V2 never stored one. Balances are unchanged (Σ payments − Σ agreed).
    @discardableResult
    static func moveAmountsToPayments(in context: ModelContext) throws -> Int {
        typealias V = LoomySchemaV3Staging
        var created = 0
        for attendance in try context.fetch(FetchDescriptor<V.Attendance>()) {
            attendance.agreedAmount = Money.decimal(attendance.agreedRate)
            attendance.isCustomPrice = isCustom(attendance)

            let paid = Money.decimal(attendance.amountPaid)
            guard paid > 0 else { continue }
            let payment = V.Payment(amount: paid, date: attendance.session?.date ?? .now, student: attendance.student)
            context.insert(payment)
            payment.attendances = [attendance]
            created += 1
        }
        try context.save()
        return created
    }

    /// A price is custom unless it equals what the subject's rates give for this session today
    /// (V2 saved prefilled prices rounded to whole numbers, so that counts as standard too).
    private static func isCustom(_ attendance: LoomySchemaV3Staging.Attendance) -> Bool {
        guard let session = attendance.session, let subject = session.subject else { return true }
        let rates = SubjectRates(
            offlineSolo: subject.offlineSoloRate, onlineSolo: subject.onlineSoloRate,
            offlineGroup: subject.offlineGroupRate, onlineGroup: subject.onlineGroupRate
        )
        let standard = PricingCalculator.sessionPrice(
            for: rates, isOnline: session.isOnline, studentCount: session.attendanceRecords.count, hours: session.hours
        )
        return SessionPayments.isCustom(Money.decimal(attendance.agreedRate), standard: standard)
    }
}
