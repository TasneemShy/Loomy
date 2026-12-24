//
//  Student.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import Foundation
import SwiftData

/// The current schema's Student. Stored properties live in `LoomySchemaV4`.
typealias Student = LoomySchemaV4.Student

extension Student {
    // MARK: - Money

    /// What the student owes for all their sessions.
    var totalAgreed: Decimal {
        attendanceRecords.reduce(0) { $0 + $1.agreedAmount }
    }

    /// Everything the student has paid.
    var totalPaid: Decimal {
        payments.reduce(0) { $0 + $1.amount }
    }

    /// Positive: in credit. Negative: owes this much.
    var balance: Decimal {
        totalPaid - totalAgreed
    }

    /// The student's payments spread over their sessions.
    var allocation: PaymentAllocation<PersistentIdentifier> {
        allocation(excluding: nil)
    }

    /// The allocation as if `excluded` had not been paid: what an edited payment's sessions owe without it.
    func allocation(excluding excluded: Payment?) -> PaymentAllocation<PersistentIdentifier> {
        allocation(excluding: excluded, price: \.agreedAmount)
    }

    /// The allocation as if `record` cost `price`: used while its price is being edited.
    func allocation(pricing record: Attendance, at price: Decimal) -> PaymentAllocation<PersistentIdentifier> {
        allocation(excluding: nil) { $0 === record ? price : $0.agreedAmount }
    }

    private func allocation(excluding excluded: Payment?, price: (Attendance) -> Decimal) -> PaymentAllocation<PersistentIdentifier> {
        PaymentAllocator.allocate(
            charges: attendanceRecords.map { (id: $0.persistentModelID, amount: price($0), date: $0.session?.date ?? .distantFuture) },
            payments: payments.filter { $0 !== excluded }
                .map { (amount: $0.amount, date: $0.date, linkedCharges: $0.attendances.map(\.persistentModelID)) }
        )
    }

    // MARK: - Time

    var onlineHours: Double {
        attendanceRecords.filter { $0.session?.isOnline == true }
            .reduce(0) { $0 + ($1.session?.hours ?? 0) }
    }

    /// In-person hours.
    var offlineHours: Double {
        attendanceRecords.filter { $0.session?.isOnline == false }
            .reduce(0) { $0 + ($1.session?.hours ?? 0) }
    }

    var totalHours: Double {
        onlineHours + offlineHours
    }
}
