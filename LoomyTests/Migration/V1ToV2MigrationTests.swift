import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct V1ToV2MigrationTests {
    private func makeStoreURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "loomy-migration-\(UUID().uuidString).store")
    }

    private func removeStore(at url: URL) {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
        }
    }

    /// Builds a store the way V1 apps wrote it, including a session left pointing at a deleted subject.
    private func seedV1Store(at url: URL) throws {
        let schema = Schema(versionedSchema: LoomySchemaV1.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = container.mainContext

        let kept = LoomySchemaV1.Subject(name: "Java")
        let deleted = LoomySchemaV1.Subject(name: "Python")
        context.insert(kept)
        context.insert(deleted)

        let sara = LoomySchemaV1.Student(name: "Sara")
        context.insert(sara)

        let javaSession = LoomySchemaV1.Session(hours: 1, isOnline: false)
        javaSession.subject = kept
        let pythonSession = LoomySchemaV1.Session(hours: 2, isOnline: true)
        pythonSession.subject = deleted
        context.insert(javaSession)
        context.insert(pythonSession)

        context.insert(LoomySchemaV1.Attendance(student: sara, session: javaSession, agreedRate: 100, amountPaid: 40))
        context.insert(LoomySchemaV1.Attendance(student: sara, session: pythonSession, agreedRate: 160, amountPaid: 200))
        try context.save()

        context.delete(deleted)
        try context.save()
    }

    @Test func clearsSessionsLeftPointingAtDeletedSubjects() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV1Store(at: url)

        let container = try LoomyStore.makeContainer(url: url)
        let context = ModelContext(container)
        let sessions = try context.fetch(FetchDescriptor<Session>(sortBy: [SortDescriptor(\.hours)]))

        #expect(sessions.count == 2)
        #expect(sessions[0].subject?.name == "Java")
        #expect(sessions[1].subject == nil)
        #expect(try context.fetchCount(FetchDescriptor<Subject>()) == 1)
    }

    @Test func keepsStudentsAttendanceAndBalances() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV1Store(at: url)

        let container = try LoomyStore.makeContainer(url: url)
        let context = ModelContext(container)
        let students = try context.fetch(FetchDescriptor<Student>())

        #expect(students.count == 1)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 2)
        let sara = try #require(students.first)
        #expect(sara.totalAgreed == 260)
        #expect(sara.totalPaid == 240)
        #expect(sara.balance == -20)
        #expect(sara.onlineHours == 2)
        #expect(sara.offlineHours == 1)
    }

    @Test func migratedSubjectsKnowTheirSessions() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV1Store(at: url)

        let container = try LoomyStore.makeContainer(url: url)
        let java = try #require(try ModelContext(container).fetch(FetchDescriptor<Subject>()).first)

        #expect(java.sessions.count == 1)
    }

    @Test func repairFindsExactlyTheDanglingSessions() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV1Store(at: url)

        let schema = Schema(versionedSchema: LoomySchemaV1.self)
        let v1 = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        #expect(try SubjectReferenceRepair.clearDanglingSubjects(in: ModelContext(v1)) == 1)
        #expect(try SubjectReferenceRepair.clearDanglingSubjects(in: ModelContext(v1)) == 0)
    }

    @Test func reopeningAMigratedStoreKeepsItsData() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV1Store(at: url)
        _ = try LoomyStore.makeContainer(url: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 2)
    }

    @Test func migratesAnEmptyStore() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        let schema = Schema(versionedSchema: LoomySchemaV1.self)
        _ = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Subject>()) == 0)
    }

    @Test func repairsEverySessionOfEveryDeletedSubjectAndLeavesTheRestAlone() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        let schema = Schema(versionedSchema: LoomySchemaV1.self)
        do {
            let v1 = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = v1.mainContext
            let kept = LoomySchemaV1.Subject(name: "Java")
            let goneA = LoomySchemaV1.Subject(name: "Python")
            let goneB = LoomySchemaV1.Subject(name: "C")
            [kept, goneA, goneB].forEach(context.insert)
            // Two sessions of one deleted subject, one of another, one kept, one that never had a subject.
            let subjects: [LoomySchemaV1.Subject?] = [kept, goneA, goneA, goneB, nil]
            for (index, subject) in subjects.enumerated() {
                let session = LoomySchemaV1.Session(hours: Double(index + 1))
                session.subject = subject
                context.insert(session)
            }
            try context.save()
            context.delete(goneA)
            context.delete(goneB)
            try context.save()

            #expect(try SubjectReferenceRepair.clearDanglingSubjects(in: ModelContext(v1)) == 3)
        }

        let migrated = ModelContext(try LoomyStore.makeContainer(url: url))
        let sessions = try migrated.fetch(FetchDescriptor<Session>(sortBy: [SortDescriptor(\.hours)]))
        #expect(sessions.map { $0.subject?.name } == ["Java", nil, nil, nil, nil])
    }

    @Test func newStoreStartsAtTheLatestVersion() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }

        let container = try LoomyStore.makeContainer(url: url)
        let context = ModelContext(container)
        let subject = Subject(name: "C#")
        let session = Session()
        session.subject = subject
        context.insert(subject)
        context.insert(session)
        try context.save()

        #expect(subject.sessions.count == 1)
        #expect(try context.fetchCount(FetchDescriptor<PaymentMethod>()) == PaymentMethodDefaults.seeds.count)
    }
}
