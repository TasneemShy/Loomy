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

    /// What was paid for this session specifically, in payments linked only to it.
    static func recordedAmount(for attendance: Attendance) -> Decimal {
        ownPayments(of: attendance).reduce(0) { $0 + $1.amount }
    }

    /// The part of this session's price covered by the student's other payments (general ones, or shared with
    /// other sessions), if the session cost `price`.
    static func paidByOtherPayments(for attendance: Attendance, price: Decimal) -> Decimal {
        let covered = attendance.student?.allocation(pricing: attendance, at: price).paid(for: attendance.persistentModelID) ?? 0
        return max(covered - recordedAmount(for: attendance), 0)
    }

    /// The "Paid" amount shown when editing this session, wherever the money came from.
    static func paidAmount(for attendance: Attendance) -> Decimal {
        recordedAmount(for: attendance) + paidByOtherPayments(for: attendance, price: attendance.agreedAmount)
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

    /// Deletes a session with the payments made only for it, so a session entered by mistake takes its money
    /// with it (as before payments existed). Payments that also cover other sessions stay, as credit.
    static func delete(_ session: Session, in context: ModelContext) {
        paymentsDeleted(with: session).forEach(context.delete)
        context.delete(session)
    }

    /// The payments `delete` takes with the session: those made only for it.
    static func paymentsDeleted(with session: Session) -> [Payment] {
        let records = Set(session.attendanceRecords.map(\.persistentModelID))
        var seen = Set<PersistentIdentifier>()
        return session.attendanceRecords.flatMap(\.payments).filter { payment in
            !payment.attendances.isEmpty
                && payment.attendances.allSatisfy { records.contains($0.persistentModelID) }
                && seen.insert(payment.persistentModelID).inserted
        }
    }

    /// Keeps payments made for this session on the session's date when the date changes.
    static func sessionDateChanged(_ session: Session) {
        for record in session.attendanceRecords {
            for payment in ownPayments(of: record) {
                payment.date = session.date
            }
        }
    }

    /// The price `attendance` would have for `hours`: custom prices keep their own hourly rate,
    /// standard ones follow the student's own price or the subject's rates for the session as it is now.
    static func price(of attendance: Attendance, forHours hours: Double) -> Decimal {
        let currentHours = attendance.session?.hours ?? hours
        guard !attendance.isCustomPrice, let session = attendance.session, let subject = session.subject else {
            return PricingCalculator.rescaledCustomPrice(attendance.agreedAmount, fromHours: currentHours, toHours: hours)
        }
        return PricingCalculator.sessionPrice(
            for: subject.rates, isOnline: session.isOnline, studentCount: session.attendanceRecords.count, hours: hours,
            ownPricePerHour: attendance.student?.pricePerHour
        )
    }

    /// A price counts as custom only if it differs from the standard price, also after V2's whole-number rounding.
    static func isCustom(_ price: Decimal, standard: Decimal?) -> Bool {
        guard let standard else { return true }
        return price != standard && price != Money.rounded(standard, scale: 0)
    }

    /// Re-prices every student in the session after its hours, type or size changed.
    /// Standard prices follow the student's own price or the subject's rates; custom prices keep their own hourly rate.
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
