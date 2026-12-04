import Foundation
import SwiftData
import Testing
@testable import Loomy

/// V2 stored `agreedRate`/`amountPaid` as Doubles on Attendance. V3 moves paid money into Payment rows.
/// The invariant (R2.6): no student's balance, paid total or agreed total changes.
@MainActor
struct V2ToV3MigrationTests {
    private typealias V2 = LoomySchemaV2

    private func makeStoreURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "loomy-v2v3-\(UUID().uuidString).store")
    }

    private func removeStore(at url: URL) {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
        }
    }

    private struct Totals: Equatable {
        var agreed: Decimal
        var paid: Decimal
        var balance: Decimal { paid - agreed }
    }

    private static func day(_ n: Int) -> Date { Date(timeIntervalSince1970: 1_780_000_000 + Double(n) * 86_400) }

    /// Writes a V2 store covering solo, group, partial, overpaid, unpaid, custom price, cents and no subject.
    /// Returns what each student's totals were in V2, computed the way V2 did.
    @discardableResult
    private func seedV2Store(at url: URL) throws -> [String: Totals] {
        let schema = Schema(versionedSchema: V2.self)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = container.mainContext

        let java = V2.Subject(name: "Java", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)
        let odd = V2.Subject(name: "Odd", offlineSolo: 41.7, onlineSolo: 41.7, offlineGroup: 41.7, onlineGroup: 41.7)
        [java, odd].forEach(context.insert)
        let sara = V2.Student(name: "Sara"), omar = V2.Student(name: "Omar"), lina = V2.Student(name: "Lina")
        [sara, omar, lina].forEach(context.insert)

        func session(_ subject: V2.Subject?, hours: Double, online: Bool, day n: Int) -> V2.Session {
            let s = V2.Session(date: Self.day(n), hours: hours, isOnline: online)
            s.subject = subject
            context.insert(s)
            return s
        }
        // Solo, paid in full, standard price.
        let s1 = session(java, hours: 1, online: false, day: 1)
        context.insert(V2.Attendance(student: sara, session: s1, agreedRate: 100, amountPaid: 100))
        // Group of two: Sara partly paid (standard), Omar overpaid with a custom price.
        let s2 = session(java, hours: 2, online: true, day: 2)
        context.insert(V2.Attendance(student: sara, session: s2, agreedRate: 100, amountPaid: 40))
        context.insert(V2.Attendance(student: omar, session: s2, agreedRate: 90, amountPaid: 150))
        // Unpaid, no subject.
        let s3 = session(nil, hours: 1, online: false, day: 3)
        context.insert(V2.Attendance(student: omar, session: s3, agreedRate: 70, amountPaid: 0))
        // Cents from a fractional rate: 41.7 × 1.5 = 62.55.
        let s4 = session(odd, hours: 1.5, online: false, day: 4)
        context.insert(V2.Attendance(student: lina, session: s4, agreedRate: 41.7 * 1.5, amountPaid: 20.25))
        // V2's Add Session screen saved the same standard price rounded to a whole number.
        let s5 = session(odd, hours: 1.5, online: false, day: 5)
        context.insert(V2.Attendance(student: lina, session: s5, agreedRate: 63, amountPaid: 0))
        try context.save()

        return [
            "Sara": Totals(agreed: 200, paid: 140),
            "Omar": Totals(agreed: 160, paid: 150),
            "Lina": Totals(agreed: Decimal(string: "125.55")!, paid: Decimal(string: "20.25")!),
        ]
    }

    @Test func everyStudentKeepsTheirBalanceAndTotals() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        let before = try seedV2Store(at: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        let students = try context.fetch(FetchDescriptor<Student>())

        #expect(students.count == 3)
        for student in students {
            let expected = try #require(before[student.name])
            #expect(Totals(agreed: student.totalAgreed, paid: student.totalPaid) == expected, "\(student.name)")
            #expect(student.balance == expected.balance, "\(student.name)")
        }
    }

    @Test func eachPaidAmountBecomesOnePaymentForItsSession() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV2Store(at: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        let payments = try context.fetch(FetchDescriptor<Payment>(sortBy: [SortDescriptor(\.date)]))

        // Four of the six attendances had something paid.
        #expect(payments.count == 4)
        for payment in payments {
            let attendance = try #require(payment.attendances.first)
            #expect(payment.attendances.count == 1)
            #expect(payment.student == attendance.student)
            #expect(payment.date == attendance.session?.date)
            #expect(payment.method == nil) // V2 never recorded how money was paid
        }
        #expect(payments.map(\.amount).sorted() == [Decimal(string: "20.25")!, 40, 100, 150]) // two share a date, so compare as a set
    }

    @Test func pricesBecomeExactDecimalsAndCustomPricesAreMarked() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV2Store(at: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        let records = try context.fetch(FetchDescriptor<Attendance>())
        func record(_ name: String, _ agreed: Decimal) throws -> Attendance {
            try #require(records.first { $0.student?.name == name && $0.agreedAmount == agreed })
        }

        #expect(try record("Sara", 100).isCustomPrice == false)        // solo, 100 × 1
        #expect(records.filter { $0.student?.name == "Sara" && !$0.isCustomPrice }.count == 2) // group 50 × 2 too
        #expect(try record("Omar", 90).isCustomPrice == true)          // standard would be 100
        #expect(try record("Omar", 70).isCustomPrice == true)          // no subject: never re-priced
        #expect(try record("Lina", Decimal(string: "62.55")!).isCustomPrice == false)
        #expect(try record("Lina", 63).isCustomPrice == false)                  // V2 rounding, still standard
    }

    @Test func sessionStatusFollowsWhatWasPaidForIt() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV2Store(at: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        let records = try context.fetch(FetchDescriptor<Attendance>())
        let saraPartial = try #require(records.first { $0.student?.name == "Sara" && $0.session?.isOnline == true })
        let omarUnpaid = try #require(records.first { $0.student?.name == "Omar" && $0.agreedAmount == 70 })

        #expect(saraPartial.paymentStatus == .partial(remaining: 60))
        // Omar's 60 overpaid on the group session now covers his older-or-newer unpaid session as credit.
        #expect(omarUnpaid.paymentStatus == .partial(remaining: 10))
    }

    @Test func seedsPaymentMethodsAndReopensCleanly() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        try seedV2Store(at: url)
        _ = try LoomyStore.makeContainer(url: url)

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        let methods = try context.fetch(FetchDescriptor<PaymentMethod>(sortBy: [SortDescriptor(\.sortOrder)]))
        #expect(methods.map(\.name) == PaymentMethodDefaults.seeds.map(\.name))
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 6)
    }

    @Test func migratesAnEmptyV2Store() throws {
        let url = makeStoreURL()
        defer { removeStore(at: url) }
        let schema = Schema(versionedSchema: V2.self)
        _ = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))

        let context = ModelContext(try LoomyStore.makeContainer(url: url))
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PaymentMethod>()) == PaymentMethodDefaults.seeds.count)
    }
}
