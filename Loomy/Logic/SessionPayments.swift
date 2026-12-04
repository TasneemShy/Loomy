//
//  SessionPayments.swift
//  Loomy
//
//  Until the payment screens arrive (T7), sessions still have a single "Paid" field per student.
//  These helpers map that field onto Payment rows linked to that one session.
//

import Foundation
import SwiftData

enum SessionPayments {
    /// Payments made for this session only (not shared with other sessions).
    static func ownPayments(of attendance: Attendance) -> [Payment] {
        attendance.payments.filter { $0.attendances.count == 1 }
    }

    /// The "Paid" amount shown when editing this session: what was paid for it specifically.
    static func recordedAmount(for attendance: Attendance) -> Decimal {
        ownPayments(of: attendance).reduce(0) { $0 + $1.amount }
    }

    /// False when a payment for this session also covers other sessions; it must be edited from the payment itself.
    static func canEditRecordedAmount(for attendance: Attendance) -> Bool {
        attendance.payments.allSatisfy { $0.attendances.count == 1 }
    }

    /// Makes the session's own payments add up to `amount`: updates the existing one, adds one, or removes them.
    /// Does nothing (returns false) when `canEditRecordedAmount` is false.
    @discardableResult
    static func setRecordedAmount(_ amount: Decimal, for attendance: Attendance, in context: ModelContext) -> Bool {
        guard canEditRecordedAmount(for: attendance) else { return false }
        let amount = max(Money.rounded(amount), 0)
        var own = ownPayments(of: attendance).sorted { $0.date < $1.date }
        guard amount != own.reduce(0, { $0 + $1.amount }) else { return true }

        if amount == 0 {
            own.forEach(context.delete)
            return true
        }
        if let first = own.first {
            first.amount = amount
            own.removeFirst()
            own.forEach(context.delete)
        } else {
            let payment = Payment(amount: amount, date: attendance.session?.date ?? .now, student: attendance.student)
            context.insert(payment)
            payment.attendances = [attendance]
        }
        return true
    }

    /// Re-prices every student in the session after its hours, type or size changed.
    /// Standard prices follow the subject's rates; custom prices keep their own hourly rate.
    static func repriceAttendances(of session: Session, previousHours: Double) {
        for record in session.attendanceRecords {
            if record.isCustomPrice {
                record.agreedAmount = PricingCalculator.rescaledCustomPrice(record.agreedAmount, fromHours: previousHours, toHours: session.hours)
            } else if let standard = record.standardPrice {
                record.agreedAmount = standard
            }
        }
    }
}
