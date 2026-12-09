//
//  PaymentMethodDefaults.swift
//  Loomy
//

import Foundation
import SwiftData

/// Groups payment methods on the dashboard (T7).
nonisolated enum PaymentMethodKind: String, CaseIterable, Sendable {
    case cash, bank, wallet, card, other
}

enum PaymentMethodDefaults {
    /// The methods a new or migrated store starts with (R2.2). Users can rename, reorder and archive them.
    static let seeds: [(name: String, systemImage: String, kind: PaymentMethodKind)] = [
        ("Cash", "banknote", .cash),
        ("PayPal", "p.circle", .wallet),
        ("Bank transfer", "building.columns", .bank),
    ]

    /// Adds the default methods when the store has none. Returns how many were added.
    @discardableResult
    static func seedIfNeeded(in context: ModelContext) throws -> Int {
        guard try context.fetchCount(FetchDescriptor<PaymentMethod>()) == 0 else { return 0 }
        for (index, seed) in seeds.enumerated() {
            context.insert(PaymentMethod(name: seed.name, systemImage: seed.systemImage, kindRaw: seed.kind.rawValue, sortOrder: index))
        }
        try context.save()
        return seeds.count
    }

    /// Defaults that earlier builds seeded and that were dropped on 2026-12-05.
    static let retiredNames = ["Bit", "PayBox"]
    static let retiredFlagKey = "didRetireOldDefaultPaymentMethods"

    /// One-time cleanup for stores seeded with the old five defaults: an untouched old default is deleted when
    /// no payment uses it and archived when one does, so old payments keep their method.
    /// Runs once per `defaults`; a method the user adds later under the same name is never touched.
    /// Returns how many methods were deleted or archived.
    @discardableResult
    static func retireOldDefaults(in context: ModelContext, defaults: UserDefaults = .standard) throws -> Int {
        guard !defaults.bool(forKey: retiredFlagKey) else { return 0 }
        var changed = 0
        for method in try context.fetch(FetchDescriptor<PaymentMethod>())
        where retiredNames.contains(method.name) && method.kindRaw == PaymentMethodKind.wallet.rawValue {
            if method.payments.isEmpty {
                context.delete(method)
                changed += 1
            } else if !method.isArchived {
                method.isArchived = true
                changed += 1
            }
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        defaults.set(true, forKey: retiredFlagKey)
        return changed
    }
}
