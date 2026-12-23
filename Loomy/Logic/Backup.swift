//
//  Backup.swift
//  Loomy
//
//  Backup and restore of all data as one JSON file (R3.3, design D5).
//  Records point at each other by their position in the file, so a backup is self-contained.
//  Money is written as text ("62.5") so no cent is lost to floating point on the way back in.
//

import Foundation
import SwiftData

nonisolated struct LoomyBackup: Codable, Equatable {
    /// Bump when the file layout changes; older files must keep restoring.
    /// 2 added a student's usual subject and own price.
    static let currentFormat = 2
    static let appName = "Loomy"

    var app = LoomyBackup.appName
    var format = LoomyBackup.currentFormat
    var createdAt: Date
    var students: [StudentRecord] = []
    var subjects: [SubjectRecord] = []
    var sessions: [SessionRecord] = []
    var attendances: [AttendanceRecord] = []
    var paymentMethods: [PaymentMethodRecord] = []
    var payments: [PaymentRecord] = []

    struct StudentRecord: Codable, Equatable {
        var name: String
        var notes: String
        var phoneNumber: String?
        var parentName: String?
        var parentPhoneNumber: String?
        var usualSubject: Int?
        var pricePerHour: String?
    }

    struct SubjectRecord: Codable, Equatable {
        var name: String
        var isUniversity: Bool
        var offlineSoloRate: Double
        var onlineSoloRate: Double
        var offlineGroupRate: Double
        var onlineGroupRate: Double
    }

    struct SessionRecord: Codable, Equatable {
        var date: Date
        var hours: Double
        var isOnline: Bool
        var subject: Int?
    }

    struct AttendanceRecord: Codable, Equatable {
        var student: Int?
        var session: Int?
        var agreedAmount: String
        var isCustomPrice: Bool
    }

    struct PaymentMethodRecord: Codable, Equatable {
        var name: String
        var systemImage: String
        var kind: String
        var sortOrder: Int
        var isArchived: Bool
    }

    struct PaymentRecord: Codable, Equatable {
        var amount: String
        var date: Date
        var note: String
        var student: Int?
        var method: Int?
        var attendances: [Int]
    }

    /// What a backup holds, to show before restoring it.
    struct Summary: Equatable {
        var createdAt: Date
        var students: Int
        var sessions: Int
        var payments: Int
    }

    var summary: Summary {
        Summary(createdAt: createdAt, students: students.count, sessions: sessions.count, payments: payments.count)
    }

    enum Problem: Error, Equatable {
        /// Not a Loomy backup at all (another JSON file, or damaged).
        case notABackup
        /// Made by a newer Loomy that this version cannot read.
        case tooNew
        /// The file is a Loomy backup but its records do not fit together.
        case damaged
    }
}

// MARK: - Writing

extension LoomyBackup {
    /// Everything in the store, in a stable order.
    @MainActor
    static func make(from context: ModelContext, now: Date = .now) throws -> LoomyBackup {
        let students = try context.fetch(FetchDescriptor<Student>()).sorted { ($0.name, $0.notes) < ($1.name, $1.notes) }
        let subjects = try context.fetch(FetchDescriptor<Subject>()).sorted { ($0.name, $0.offlineSoloRate) < ($1.name, $1.offlineSoloRate) }
        // Ties are broken on every field, so the same data always gives the same file.
        let sessions = try context.fetch(FetchDescriptor<Session>()).sorted {
            ($0.date, $0.hours, $0.isOnline ? 1 : 0, $0.subject?.name ?? "") < ($1.date, $1.hours, $1.isOnline ? 1 : 0, $1.subject?.name ?? "")
        }
        let methods = try context.fetch(FetchDescriptor<PaymentMethod>()).sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }
        let payments = try context.fetch(FetchDescriptor<Payment>()).sorted {
            ($0.date, $0.student?.name ?? "", $0.amount, $0.note) < ($1.date, $1.student?.name ?? "", $1.amount, $1.note)
        }
        let byStudent: (Attendance, Attendance) -> Bool = {
            ($0.student?.name ?? "", $0.agreedAmount) < ($1.student?.name ?? "", $1.agreedAmount)
        }
        let attendances = sessions.flatMap { $0.attendanceRecords.sorted(by: byStudent) }
            + (try context.fetch(FetchDescriptor<Attendance>())).filter { $0.session == nil }.sorted(by: byStudent)

        func index<T: PersistentModel>(_ list: [T]) -> [PersistentIdentifier: Int] {
            Dictionary(list.enumerated().map { ($0.element.persistentModelID, $0.offset) }, uniquingKeysWith: { first, _ in first })
        }
        let studentIndex = index(students), subjectIndex = index(subjects), sessionIndex = index(sessions)
        let methodIndex = index(methods), attendanceIndex = index(attendances)

        var backup = LoomyBackup(createdAt: now)
        backup.students = students.map {
            StudentRecord(name: $0.name, notes: $0.notes, phoneNumber: $0.phoneNumber,
                          parentName: $0.parentName, parentPhoneNumber: $0.parentPhoneNumber,
                          usualSubject: $0.usualSubject.flatMap { subjectIndex[$0.persistentModelID] },
                          pricePerHour: $0.pricePerHour.map(text))
        }
        backup.subjects = subjects.map {
            SubjectRecord(name: $0.name, isUniversity: $0.isUniversity, offlineSoloRate: $0.offlineSoloRate,
                          onlineSoloRate: $0.onlineSoloRate, offlineGroupRate: $0.offlineGroupRate, onlineGroupRate: $0.onlineGroupRate)
        }
        backup.sessions = sessions.map {
            SessionRecord(date: $0.date, hours: $0.hours, isOnline: $0.isOnline,
                          subject: $0.subject.flatMap { subjectIndex[$0.persistentModelID] })
        }
        backup.attendances = attendances.map {
            AttendanceRecord(student: $0.student.flatMap { studentIndex[$0.persistentModelID] },
                             session: $0.session.flatMap { sessionIndex[$0.persistentModelID] },
                             agreedAmount: text($0.agreedAmount), isCustomPrice: $0.isCustomPrice)
        }
        backup.paymentMethods = methods.map {
            PaymentMethodRecord(name: $0.name, systemImage: $0.systemImage, kind: $0.kindRaw,
                                sortOrder: $0.sortOrder, isArchived: $0.isArchived)
        }
        backup.payments = payments.map {
            PaymentRecord(amount: text($0.amount), date: $0.date, note: $0.note,
                          student: $0.student.flatMap { studentIndex[$0.persistentModelID] },
                          method: $0.method.flatMap { methodIndex[$0.persistentModelID] },
                          attendances: $0.attendances.compactMap { attendanceIndex[$0.persistentModelID] }.sorted())
        }
        return backup
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        // Dates as seconds since 2001, exactly as stored, so a restore gives back the same instant.
        encoder.dateEncodingStrategy = .deferredToDate
        return try encoder.encode(self)
    }

    /// "Loomy Backup 2026-12-10"
    static func fileName(for date: Date) -> String {
        "Loomy Backup \(CSV.day(date))"
    }

    private static func text(_ amount: Decimal) -> String {
        NSDecimalNumber(decimal: amount).description(withLocale: Locale(identifier: "en_US_POSIX"))
    }
}

// MARK: - Reading

extension LoomyBackup {
    /// Reads and checks a backup without touching any data.
    static func decode(_ data: Data) throws -> LoomyBackup {
        struct Header: Decodable { var app: String?; var format: Int? }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        guard let header = try? decoder.decode(Header.self, from: data),
              header.app == appName, let format = header.format, format >= 1 else {
            throw Problem.notABackup
        }
        guard format <= currentFormat else { throw Problem.tooNew }
        guard let backup = try? decoder.decode(LoomyBackup.self, from: data) else { throw Problem.damaged }
        try backup.validate()
        return backup
    }

    /// Every reference points at a record in the file and every amount is a number.
    func validate() throws {
        func inRange(_ i: Int?, _ count: Int) -> Bool { i.map { (0..<count).contains($0) } ?? true }
        let ok = students.allSatisfy { student in
                inRange(student.usualSubject, subjects.count)
                    && (student.pricePerHour.map { Self.amount($0).map { $0 >= 0 } ?? false } ?? true)
            }
            && sessions.allSatisfy { inRange($0.subject, subjects.count) && $0.hours.isFinite }
            && attendances.allSatisfy {
                inRange($0.student, students.count) && inRange($0.session, sessions.count) && Self.amount($0.agreedAmount) != nil
            }
            && payments.allSatisfy { payment in
                inRange(payment.student, students.count) && inRange(payment.method, paymentMethods.count)
                    && payment.attendances.allSatisfy { inRange($0, attendances.count) }
                    && Self.amount(payment.amount) != nil
            }
            && subjects.allSatisfy { [$0.offlineSoloRate, $0.onlineSoloRate, $0.offlineGroupRate, $0.onlineGroupRate].allSatisfy(\.isFinite) }
        guard ok else { throw Problem.damaged }
    }

    static func amount(_ text: String) -> Decimal? {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }
}

// MARK: - Restoring

extension LoomyBackup {
    /// Replaces everything in the store with this backup, as one save. If saving fails nothing is
    /// changed: the deletes and inserts are rolled back together (see `Persistence.saveAction`).
    @MainActor
    func restore(into context: some RestoringContext) throws {
        try validate()
        try context.deleteAll()
        let model = context.modelContext

        let studentRecords = students
        let students = studentRecords.map {
            Student(name: $0.name, notes: $0.notes, phoneNumber: $0.phoneNumber,
                    parentName: $0.parentName, parentPhoneNumber: $0.parentPhoneNumber,
                    pricePerHour: $0.pricePerHour.flatMap(Self.amount))
        }
        let subjects = subjects.map {
            Subject(name: $0.name, offlineSolo: $0.offlineSoloRate, onlineSolo: $0.onlineSoloRate,
                    offlineGroup: $0.offlineGroupRate, onlineGroup: $0.onlineGroupRate, isUniversity: $0.isUniversity)
        }
        let sessions = sessions.map { record in
            let session = Session(date: record.date, hours: record.hours, isOnline: record.isOnline)
            model.insert(session)
            session.subject = record.subject.map { subjects[$0] }
            return session
        }
        students.forEach(model.insert)
        subjects.forEach(model.insert)
        for (student, record) in zip(students, studentRecords) {
            student.usualSubject = record.usualSubject.map { subjects[$0] }
        }
        let attendances = attendances.map { record in
            let attendance = Attendance(agreedAmount: Self.amount(record.agreedAmount) ?? 0, isCustomPrice: record.isCustomPrice)
            model.insert(attendance)
            attendance.student = record.student.map { students[$0] }
            attendance.session = record.session.map { sessions[$0] }
            return attendance
        }
        let methods = paymentMethods.map {
            PaymentMethod(name: $0.name, systemImage: $0.systemImage, kindRaw: $0.kind,
                          sortOrder: $0.sortOrder, isArchived: $0.isArchived)
        }
        methods.forEach(model.insert)
        for record in payments {
            let payment = Payment(amount: Self.amount(record.amount) ?? 0, date: record.date, note: record.note)
            model.insert(payment)
            payment.student = record.student.map { students[$0] }
            payment.method = record.method.map { methods[$0] }
            payment.attendances = record.attendances.map { attendances[$0] }
        }
        try Persistence.saveAction(context)
    }
}

/// A context a backup can be restored into. Tests wrap a real one to make saving fail.
@MainActor
protocol RestoringContext: SavingContext {
    var modelContext: ModelContext { get }
}

extension RestoringContext {
    /// Marks every record for deletion; nothing is removed until the save. Throws rather than
    /// skip a type it could not read, which would mix old and restored data.
    func deleteAll(keepingPaymentMethods: Bool = false) throws {
        let context = modelContext
        func deleteEvery<T: PersistentModel>(_ type: T.Type) throws {
            for item in try context.fetch(FetchDescriptor<T>()) { context.delete(item) }
        }
        try deleteEvery(Payment.self)
        try deleteEvery(Attendance.self)
        try deleteEvery(Session.self)
        try deleteEvery(Student.self)
        try deleteEvery(Subject.self)
        if !keepingPaymentMethods { try deleteEvery(PaymentMethod.self) }
    }

    /// Settings › Clear All Data: deletes every student, subject, session and payment as one save.
    /// Payment methods are kept (they are set-up, not records). If anything fails nothing is deleted.
    func clearAllRecords() throws {
        do {
            try deleteAll(keepingPaymentMethods: true)
        } catch {
            rollback() // a type that could not be read: keep everything rather than delete part
            throw error
        }
        try Persistence.saveAction(self)
    }
}

extension ModelContext: RestoringContext {
    var modelContext: ModelContext { self }
}
