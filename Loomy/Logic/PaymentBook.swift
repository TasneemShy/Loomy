//
//  PaymentBook.swift
//  Loomy
//
//  Recording, changing and removing a student's payments (R2.3–R2.5).
//  Payments stay editable and deletable at any time (Q3, decided 2026-12-05).
//

import Foundation
import SwiftData

enum PaymentBook {
    enum Problem: Error, Equatable {
        case amountNotPositive
        case sessionOfAnotherStudent
        /// The student was deleted, or replaced by a restore; a payment saved now would belong to nobody.
        case noStudent
    }

    /// What the record-payment form collects.
    struct Draft {
        var amount: Decimal
        var date: Date
        var note: String = ""
        var method: PaymentMethod?
        /// Sessions the payment is for. Empty: general credit, used for the oldest unpaid sessions.
        var sessions: [Attendance] = []
    }

    /// Adds a payment from `student`.
    @discardableResult
    static func record(_ draft: Draft, for student: Student, in context: ModelContext) throws -> Payment {
        guard !student.isGone else { throw Problem.noStudent }
        let amount = try validatedAmount(draft, for: student)
        // Insert first, then connect relationships: SwiftData needs both ends in the context.
        let payment = Payment(amount: amount, date: draft.date, note: trimmed(draft.note))
        context.insert(payment)
        payment.student = student
        payment.method = draft.method
        payment.attendances = draft.sessions
        return payment
    }

    /// Replaces everything about an existing payment except who paid it.
    static func update(_ payment: Payment, with draft: Draft) throws {
        guard !payment.isGone, let student = payment.student, !student.isGone else { throw Problem.noStudent }
        let amount = try validatedAmount(draft, for: student)
        payment.amount = amount
        payment.date = draft.date
        payment.note = trimmed(draft.note)
        payment.method = draft.method
        payment.attendances = draft.sessions
    }

    static func delete(_ payment: Payment, in context: ModelContext) {
        context.delete(payment)
    }

    /// Sessions a payment can be linked to: those not fully paid without `editing` (the payment being edited,
    /// whose own money must not hide the sessions it pays), plus the ones it is already linked to.
    /// Oldest first, as debts are settled.
    static func linkableSessions(of student: Student, editing: Payment? = nil) -> [Attendance] {
        let allocation = student.allocation(excluding: editing)
        let linkedIDs = Set((editing?.attendances ?? []).map(\.persistentModelID))
        return student.attendanceRecords
            .filter { linkedIDs.contains($0.persistentModelID) || allocation.status(for: $0.persistentModelID) != .paid }
            .sorted { ($0.session?.date ?? .distantFuture) < ($1.session?.date ?? .distantFuture) }
    }

    /// What is still owed on `sessions` without `editing`; a new payment for them is pre-filled with it.
    static func remaining(on sessions: [Attendance], of student: Student, editing: Payment? = nil) -> Decimal {
        let allocation = student.allocation(excluding: editing)
        return sessions.reduce(0) { total, record in
            total + max(record.agreedAmount - allocation.paid(for: record.persistentModelID), 0)
        }
    }

    private static func validatedAmount(_ draft: Draft, for student: Student) throws -> Decimal {
        let amount = Money.rounded(draft.amount)
        guard amount > 0 else { throw Problem.amountNotPositive }
        let studentID = student.persistentModelID
        guard draft.sessions.allSatisfy({ $0.student?.persistentModelID == studentID }) else {
            throw Problem.sessionOfAnotherStudent
        }
        return amount
    }

    private static func trimmed(_ note: String) -> String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
