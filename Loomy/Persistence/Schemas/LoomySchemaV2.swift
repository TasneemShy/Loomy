//
//  LoomySchemaV2.swift
//  Loomy
//
//  V2 (T2a): Subject owns the inverse of Session.subject, so deleting a subject nullifies its sessions
//  instead of leaving them pointing at a deleted object. App code uses these types through the
//  typealiases in Loomy/Models; computed properties live there as extensions.
//

import Foundation
import SwiftData

enum LoomySchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Student.self, Subject.self, Session.self, Attendance.self]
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
        /// Hourly rate × hours: the total agreed for this student in this session.
        var agreedRate: Double
        var amountPaid: Double

        var student: Student?
        var session: Session?

        init(
            student: Student? = nil,
            session: Session? = nil,
            agreedRate: Double = 0,
            amountPaid: Double = 0
        ) {
            self.student = student
            self.session = session
            self.agreedRate = agreedRate
            self.amountPaid = amountPaid
        }
    }
}
