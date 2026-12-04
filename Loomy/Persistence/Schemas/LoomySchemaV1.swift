//
//  LoomySchemaV1.swift
//  Loomy
//
//  Frozen: the schema every install shipped with before versioning (up to T2).
//  Never edit it; it must match existing stores exactly so SwiftData can recognise them.
//

import Foundation
import SwiftData

enum LoomySchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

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

        @Relationship(deleteRule: .cascade, inverse: \Attendance.student)
        var attendanceRecords: [Attendance] = []

        init(name: String) {
            self.name = name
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

        init(name: String, isUniversity: Bool = true) {
            self.name = name
            self.isUniversity = isUniversity
            self.offlineSoloRate = 0
            self.onlineSoloRate = 0
            self.offlineGroupRate = 0
            self.onlineGroupRate = 0
        }
    }

    @Model
    final class Session {
        var date: Date
        var hours: Double
        var isOnline: Bool

        @Relationship(deleteRule: .nullify)
        var subject: Subject?

        @Relationship(deleteRule: .cascade, inverse: \Attendance.session)
        var attendanceRecords: [Attendance] = []

        init(date: Date = .now, hours: Double = 1, isOnline: Bool = false) {
            self.date = date
            self.hours = hours
            self.isOnline = isOnline
        }
    }

    @Model
    final class Attendance {
        var agreedRate: Double
        var amountPaid: Double
        var student: Student?
        var session: Session?

        init(student: Student? = nil, session: Session? = nil, agreedRate: Double = 0, amountPaid: Double = 0) {
            self.student = student
            self.session = session
            self.agreedRate = agreedRate
            self.amountPaid = amountPaid
        }
    }
}
