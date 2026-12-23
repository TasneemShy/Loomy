//
//  Attendance.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import Foundation
import SwiftData

/// The current schema's Attendance: one student in one session and what they owe for it.
/// Stored properties live in `LoomySchemaV4`.
typealias Attendance = LoomySchemaV4.Attendance

extension Attendance {
    /// How much of this session is covered, after the student's payments are allocated (see `PaymentAllocator`).
    var paidAmount: Decimal {
        student?.allocation.paid(for: persistentModelID) ?? 0
    }

    var paymentStatus: PaymentStatus {
        guard let student else { return agreedAmount > 0 ? .unpaid : .paid }
        return student.allocation.status(for: persistentModelID)
    }

    var isFullyPaid: Bool { paymentStatus == .paid }

    /// The default price for this student today, from their own price or the subject's rates; nil without a subject.
    var standardPrice: Decimal? {
        guard let session, let subject = session.subject else { return nil }
        return PricingCalculator.sessionPrice(
            for: subject.rates,
            isOnline: session.isOnline,
            studentCount: session.attendanceRecords.count,
            hours: session.hours,
            ownPricePerHour: student?.pricePerHour
        )
    }
}
