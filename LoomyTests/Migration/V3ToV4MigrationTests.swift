import Foundation
import SwiftData
import Testing
@testable import Loomy

/// V4 adds a student's usual subject and own price. Nothing that was there before may change.
@MainActor
struct V3ToV4MigrationTests {
    private typealias V3 = LoomySchemaV3

    private func withV3Store(_ check: (ModelContext) throws -> Void) throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "loomy-v3v4-\(UUID().uuidString).store")
        defer {
            for suffix in ["", "-shm", "-wal"] {
                try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
            }
        }
        try seed(at: url)
        try check(ModelContext(try LoomyStore.makeContainer(url: url)))
    }

    /// Solo, group, custom price, no subject; payments linked, shared, unlinked and with a method.
    private func seed(at url: URL) throws {
        let schema = Schema(versionedSchema: V3.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = container.mainContext
        let math = V3.Subject(name: "Math", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50, isUniversity: false)
        let lina = V3.Student(name: "Lina", notes: "Exam", phoneNumber: "050", parentName: "Rana", parentPhoneNumber: "051")
        let omar = V3.Student(name: "Omar")
        let cash = V3.PaymentMethod(name: "Cash", systemImage: "banknote", kindRaw: "cash", sortOrder: 0)
        context.insert(math); context.insert(lina); context.insert(omar); context.insert(cash)

        let sessions = [V3.Session(hours: 1), V3.Session(hours: 2, isOnline: true), V3.Session(hours: 1.5)]
        sessions.forEach(context.insert)
        sessions[0].subject = math
        sessions[1].subject = math
        let solo = V3.Attendance(student: lina, session: sessions[0], agreedAmount: 100)
        let group = V3.Attendance(student: lina, session: sessions[1], agreedAmount: Decimal(string: "62.55")!, isCustomPrice: true)
        let other = V3.Attendance(student: omar, session: sessions[1], agreedAmount: 100)
        let noSubject = V3.Attendance(student: omar, session: sessions[2], agreedAmount: 70)
        [solo, group, other, noSubject].forEach(context.insert)

        let shared = V3.Payment(amount: 150, note: "two lessons", student: lina, method: cash)
        let credit = V3.Payment(amount: Decimal(string: "20.25")!, student: omar)
        context.insert(shared); context.insert(credit)
        shared.attendances = [solo, group]
        try context.save()
    }

    @Test func everythingFromV3IsKept() throws {
        try withV3Store { context in
            let students = try context.fetch(FetchDescriptor<Student>(sortBy: [SortDescriptor(\.name)]))
            #expect(students.map(\.name) == ["Lina", "Omar"])
            let lina = students[0], omar = students[1]
            #expect([lina.notes, lina.phoneNumber, lina.parentName, lina.parentPhoneNumber] == ["Exam", "050", "Rana", "051"])
            #expect(lina.totalAgreed == Decimal(string: "162.55")!)
            #expect(lina.balance == Decimal(string: "-12.55")!)
            #expect(omar.balance == Decimal(string: "-149.75")!)

            let payment = try #require(lina.payments.first)
            #expect(payment.attendances.count == 2)
            #expect(payment.method?.name == "Cash")
            #expect(lina.attendanceRecords.filter(\.isCustomPrice).map(\.agreedAmount) == [Decimal(string: "62.55")!])
            let sessions = try context.fetch(FetchDescriptor<Session>())
            #expect(sessions.count == 3)
            #expect(sessions.filter { $0.subject?.name == "Math" }.count == 2)
            #expect(try context.fetch(FetchDescriptor<Subject>()).map(\.rates)
                    == [SubjectRates(offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)])
        }
    }

    @Test func theNewFieldsStartEmptyAndCanBeSaved() throws {
        try withV3Store { context in
            let lina = try #require(try context.fetch(FetchDescriptor<Student>()).first { $0.name == "Lina" })
            let math = try #require(try context.fetch(FetchDescriptor<Subject>()).first)
            #expect(lina.usualSubject == nil && lina.pricePerHour == nil)
            #expect(math.usualStudents.isEmpty)

            lina.usualSubject = math
            lina.pricePerHour = Decimal(string: "82.5")!
            try context.save()
            let again = try #require(try ModelContext(context.container).fetch(FetchDescriptor<Student>()).first { $0.name == "Lina" })
            #expect(again.usualSubject?.name == "Math")
            #expect(again.pricePerHour == Decimal(string: "82.5")!)
        }
    }
}
