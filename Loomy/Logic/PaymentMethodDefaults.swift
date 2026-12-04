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
        ("Bank transfer", "building.columns", .bank),
        ("Bit", "iphone", .wallet),
        ("PayBox", "iphone", .wallet),
        ("PayPal", "p.circle", .wallet),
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
}
