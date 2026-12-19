//
//  SessionChanges.swift
//  Loomy
//
//  Correcting a saved session: its subject and who was in it. Prices set by hand are never replaced.
//

import Foundation
import SwiftData

enum SessionChanges {
    /// Moves the session to another subject, with that subject's standard prices.
    /// A session that lost its subject (deleted later) keeps what was agreed: only the name was missing.
    static func setSubject(_ subject: Subject, of session: Session) {
        guard session.subject !== subject else { return }
        let hadSubject = session.subject != nil
        session.subject = subject
        for record in session.attendanceRecords where !record.isCustomPrice {
            guard let standard = record.standardPrice else { continue }
            if hadSubject || record.agreedAmount == 0 {
                record.agreedAmount = standard
            } else {
                record.isCustomPrice = SessionPayments.isCustom(record.agreedAmount, standard: standard)
            }
        }
    }

    /// The students who are not in the session yet, in the order given.
    static func studentsToAdd(to session: Session, from students: [Student]) -> [Student] {
        let present = Set(session.attendanceRecords.compactMap { $0.student?.persistentModelID })
        return students.filter { !present.contains($0.persistentModelID) }
    }

    /// Adds students at the standard price, or 0 when the session has no subject to take it from.
    static func add(_ students: [Student], to session: Session, in context: ModelContext) {
        let sizeBefore = session.attendanceRecords.count
        let added = studentsToAdd(to: session, from: students).map { student in
            let record = Attendance(student: student, session: session)
            context.insert(record)
            return record
        }
        repriceIfGroupChanged(session, from: sizeBefore)
        // After everyone is in, so each pays the price for the final group.
        for record in added {
            record.agreedAmount = record.standardPrice ?? 0
        }
    }

    /// Takes a student out of the session. What they paid stays theirs, no longer tied to this session.
    static func remove(_ record: Attendance, in context: ModelContext) {
        let session = record.session
        let sizeBefore = session?.attendanceRecords.count ?? 0
        record.payments = []
        record.session = nil
        context.delete(record)
        if let session { repriceIfGroupChanged(session, from: sizeBefore) }
    }

    /// Solo and group prices differ, so crossing that line re-prices the others. A third student changes nobody's
    /// price, and must not pull in rates that were edited since.
    private static func repriceIfGroupChanged(_ session: Session, from sizeBefore: Int) {
        let isGroup = PricingCalculator.isGroup(studentCount: session.attendanceRecords.count)
        guard isGroup != PricingCalculator.isGroup(studentCount: sizeBefore) else { return }
        SessionPayments.repriceAttendances(of: session, previousHours: session.hours)
    }
}
