//
//  LoomySchemaV3Staging.swift
//  Loomy
//
//  Step between V2 and V3 (T6). Identical to V3 plus the V2 fields `agreedRate` and `amountPaid`, so the
//  migration can read them and create Payment rows in `didMigrate`. Never used by the app directly. Frozen.
//

import Foundation
import SwiftData

enum LoomySchemaV3Staging: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 1, 0)

    static var models: [any PersistentModel.Type] {
        [Student.self, Subject.self, Session.self, Attendance.self, Payment.self, PaymentMethod.self]
    }

    @Model
    final class Student {
        var name: String
        var notes: String = ""
        var phoneNumber: String?
        var parentName: String?
        var parentPhoneNumber: String?

        /// Deleting a student deletes their attendance and what they owe.
        @Relationship(deleteRule: .cascade, inverse: \Attendance.student)
        var attendanceRecords: [Attendance] = []

        /// Deleting a student deletes the payments they made.
        @Relationship(deleteRule: .cascade, inverse: \Payment.student)
        var payments: [Payment] = []

        init(
            name: String,
            notes: String = "",
            phoneNumber: String? = nil,
            parentName: String? = nil,
            parentPhoneNumber: String? = nil
        ) {
            self.name = name
            self.notes = notes
            self.phoneNumber = phoneNumber
            self.parentName = parentName
            self.parentPhoneNumber = parentPhoneNumber
        }
    }

    @Model
    final class Subject {
        var name: String
        var isUniversity: Bool
        var offlineSoloRate: Double
        var onlineSoloRate: Double
        var offlineGroupRate: Double
        var onlineGroupRate: Double

        /// Deleting a subject keeps its sessions; their `subject` becomes nil.
        @Relationship(deleteRule: .nullify, inverse: \Session.subject)
        var sessions: [Session] = []

        init(
            name: String,
            offlineSolo: Double = 0,
            onlineSolo: Double = 0,
            offlineGroup: Double = 0,
            onlineGroup: Double = 0,
            isUniversity: Bool = true
        ) {
            self.name = name
            self.isUniversity = isUniversity
            self.offlineSoloRate = offlineSolo
            self.onlineSoloRate = onlineSolo
            self.offlineGroupRate = offlineGroup
            self.onlineGroupRate = onlineGroup
        }
    }

    @Model
    final class Session {
        var date: Date
        var hours: Double
        var isOnline: Bool

        var subject: Subject?

        /// Deleting a session deletes its attendance records.
        @Relationship(deleteRule: .cascade, inverse: \Attendance.session)
        var attendanceRecords: [Attendance] = []

        init(date: Date = .now, hours: Double = 1.0, isOnline: Bool = false) {
            self.date = date
            self.hours = hours
            self.isOnline = isOnline
        }
    }

    @Model
    final class Attendance {
        /// Legacy V2 fields, kept only so the V2 → V3 migration can turn them into payments. Removed in V3.
        var agreedRate: Double
        var amountPaid: Double

        /// What this student owes for this session (hourly rate × hours unless set by hand).
        var agreedAmount: Decimal = 0
        /// True when `agreedAmount` was set by hand; changing the session's hours or type then leaves it alone.
        var isCustomPrice: Bool = false

        var student: Student?
        var session: Session?

        /// Payments made explicitly for this session. Removing a payment or this attendance only unlinks them.
        @Relationship(deleteRule: .nullify, inverse: \Payment.attendances)
        var payments: [Payment] = []

        init(
            student: Student? = nil,
            session: Session? = nil,
            agreedRate: Double = 0,
            amountPaid: Double = 0,
            agreedAmount: Decimal = 0,
            isCustomPrice: Bool = false
        ) {
            self.student = student
            self.session = session
            self.agreedRate = agreedRate
            self.amountPaid = amountPaid
            self.agreedAmount = agreedAmount
            self.isCustomPrice = isCustomPrice
        }
    }

    /// Money a student handed over, on one date, by one method.
    @Model
    final class Payment {
        var amount: Decimal = 0
        var date: Date = Date.now
        var note: String = ""

        var student: Student?
        /// nil when the method was not recorded (every payment migrated from V2).
        var method: PaymentMethod?
        /// Sessions this payment was made for. Empty means general credit, used for the oldest unpaid sessions.
        var attendances: [Attendance] = []

        init(amount: Decimal, date: Date = .now, note: String = "", student: Student? = nil, method: PaymentMethod? = nil) {
            self.amount = amount
            self.date = date
            self.note = note
            self.student = student
            self.method = method
        }
    }

    /// A way of paying (Cash, Bit, …). Archived instead of deleted so old payments keep their method.
    @Model
    final class PaymentMethod {
        var name: String = ""
        var systemImage: String = "banknote"
        /// `PaymentMethodKind` raw value; groups methods on the dashboard.
        var kindRaw: String = "other"
        var sortOrder: Int = 0
        var isArchived: Bool = false

        @Relationship(deleteRule: .nullify, inverse: \Payment.method)
        var payments: [Payment] = []

        init(name: String, systemImage: String, kindRaw: String, sortOrder: Int, isArchived: Bool = false) {
            self.name = name
            self.systemImage = systemImage
            self.kindRaw = kindRaw
            self.sortOrder = sortOrder
            self.isArchived = isArchived
        }
    }
}
