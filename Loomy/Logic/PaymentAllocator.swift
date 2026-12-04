//
//  PaymentAllocator.swift
//  Loomy
//
//  Which sessions a student's payments cover (D2). Computed, never stored, so editing a payment or a price
//  can never leave a stale "paid" flag behind.
//

import Foundation

/// How much of one session's price is covered.
nonisolated enum PaymentStatus: Equatable, Sendable {
    case paid
    case partial(remaining: Decimal)
    case unpaid
}

nonisolated struct PaymentAllocation<ID: Hashable & Sendable>: Sendable {
    /// Amount applied to each charge.
    let paidByCharge: [ID: Decimal]
    let agreedByCharge: [ID: Decimal]
    /// Paid money not needed by any charge (the student is in credit by at least this much).
    let unusedCredit: Decimal

    func paid(for charge: ID) -> Decimal { paidByCharge[charge] ?? 0 }

    func status(for charge: ID) -> PaymentStatus {
        let agreed = agreedByCharge[charge] ?? 0
        let paid = paid(for: charge)
        if paid >= agreed { return .paid }
        if paid == 0 { return .unpaid }
        return .partial(remaining: agreed - paid)
    }
}

nonisolated enum PaymentAllocator {
    /// 1. Each payment covers the charges it is linked to, oldest first.
    /// 2. Whatever is left over from all payments is credit, which covers the remaining charges oldest first.
    /// Negative or zero amounts are ignored. The total applied never exceeds the total paid.
    static func allocate<ID: Hashable & Sendable>(
        charges: [(id: ID, amount: Decimal, date: Date)],
        payments: [(amount: Decimal, date: Date, linkedCharges: [ID])]
    ) -> PaymentAllocation<ID> {
        let order = charges.enumerated().sorted { a, b in
            a.element.date != b.element.date ? a.element.date < b.element.date : a.offset < b.offset
        }.map(\.element)
        let rank = Dictionary(order.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })

        var remaining = Dictionary(charges.map { ($0.id, max($0.amount, 0)) }, uniquingKeysWith: { first, _ in first })
        var paid: [ID: Decimal] = [:]
        var credit: Decimal = 0

        func apply(_ amount: inout Decimal, to id: ID) {
            guard amount > 0, let owed = remaining[id], owed > 0 else { return }
            let used = min(amount, owed)
            remaining[id] = owed - used
            paid[id, default: 0] += used
            amount -= used
        }

        for payment in payments.sorted(by: { $0.date != $1.date ? $0.date < $1.date : $0.amount > $1.amount }) {
            var left = max(payment.amount, 0)
            let linked = Set(payment.linkedCharges).filter { rank[$0] != nil }.sorted { rank[$0]! < rank[$1]! }
            for id in linked { apply(&left, to: id) }
            credit += left
        }
        for charge in order { apply(&credit, to: charge.id) }

        return PaymentAllocation(
            paidByCharge: paid,
            agreedByCharge: Dictionary(charges.map { ($0.id, $0.amount) }, uniquingKeysWith: { first, _ in first }),
            unusedCredit: credit
        )
    }
}
