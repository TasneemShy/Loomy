//
//  ExportBackupTests.swift
//  LoomyTests
//
//  R3.2 (CSV and PDF statement) and R3.3 (backup and restore).
//

import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Loomy

private struct DiskFull: Error {}

/// A real context whose save fails, to see that a failed restore changes nothing.
@MainActor
private final class FailingRestoreContext: RestoringContext {
    let modelContext: ModelContext
    init(_ context: ModelContext) { modelContext = context }
    var hasChanges: Bool { modelContext.hasChanges }
    func save() throws { throw DiskFull() }
    func rollback() { modelContext.rollback() }
}

@MainActor
struct ExportBackupTests {
    let fixedNow = Date(timeIntervalSinceReferenceDate: 818_600_000.123_456)

    private func emptyContext() throws -> ModelContext {
        ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
    }

    /// Two students, two subjects, three sessions (one without a subject), a custom price,
    /// payments linked and unlinked, an archived method.
    @discardableResult
    private func fill(_ context: ModelContext) throws -> (lina: Student, omar: Student) {
        let lina = Student(name: "Lina, \"the star\"", notes: "Line one\nline two", phoneNumber: "050", parentName: "Rana")
        let omar = Student(name: "=Omar")
        let math = Subject(name: "Math", offlineSolo: 90, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50, isUniversity: false)
        let java = Subject(name: "Java", offlineSolo: 120.5)
        let cash = PaymentMethod(name: "Cash", systemImage: "banknote", kindRaw: "cash", sortOrder: 0)
        let old = PaymentMethod(name: "Bit", systemImage: "iphone", kindRaw: "wallet", sortOrder: 1, isArchived: true)
        [lina, omar].forEach(context.insert)
        [math, java].forEach(context.insert)
        lina.usualSubject = math
        lina.pricePerHour = Decimal(string: "82.5")!
        [cash, old].forEach(context.insert)

        let s1 = Session(date: fixedNow.addingTimeInterval(-86_400 * 3), hours: 1.5, isOnline: false)
        let s2 = Session(date: fixedNow.addingTimeInterval(-86_400 * 2), hours: 1, isOnline: true)
        let s3 = Session(date: fixedNow.addingTimeInterval(-86_400), hours: 2, isOnline: false)
        [s1, s2, s3].forEach(context.insert)
        s1.subject = math
        s2.subject = java

        let a1 = Attendance(student: lina, session: s1, agreedAmount: Decimal(string: "62.5")!, isCustomPrice: true)
        let a2 = Attendance(student: lina, session: s2, agreedAmount: Decimal(string: "33.33")!)
        let a3 = Attendance(student: omar, session: s3, agreedAmount: 100)
        [a1, a2, a3].forEach(context.insert)

        let p1 = Payment(amount: Decimal(string: "62.5")!, date: fixedNow.addingTimeInterval(-86_400 * 2.5), note: "for Sunday", student: lina, method: cash)
        let p2 = Payment(amount: Decimal(string: "10.1")!, date: fixedNow, student: lina, method: old)
        let p3 = Payment(amount: 40, date: fixedNow, student: omar)
        [p1, p2, p3].forEach(context.insert)
        p1.attendances = [a1]
        try context.save()
        return (lina, omar)
    }

    // MARK: - Backup

    @Test func aBackupRestoresEverythingExactly() throws {
        let source = try emptyContext()
        try fill(source)
        let backup = try LoomyBackup.make(from: source, now: fixedNow)
        let decoded = try LoomyBackup.decode(try backup.encoded())
        #expect(decoded == backup)

        let target = try emptyContext()
        try decoded.restore(into: target)
        #expect(try LoomyBackup.make(from: target, now: fixedNow) == backup)

        let lina = try #require(try target.fetch(FetchDescriptor<Student>()).first { $0.name.hasPrefix("Lina") })
        #expect(lina.usualSubject?.name == "Math")
        #expect(lina.pricePerHour == Decimal(string: "82.5")!)
        #expect(lina.totalAgreed == Decimal(string: "95.83")!)
        #expect(lina.totalPaid == Decimal(string: "72.6")!)
        #expect(lina.payments.first { $0.note == "for Sunday" }?.attendances.first?.agreedAmount == Decimal(string: "62.5")!)
        #expect(try target.fetch(FetchDescriptor<PaymentMethod>()).contains { $0.name == "Bit" && $0.isArchived })
        #expect(try target.fetch(FetchDescriptor<Session>()).contains { $0.subject == nil })
    }

    /// Files saved before students had a usual subject and an own price.
    @Test func aBackupInTheFirstFormatStillRestores() throws {
        let source = try emptyContext()
        try fill(source)
        var file = try #require(try JSONSerialization.jsonObject(with: LoomyBackup.make(from: source).encoded()) as? [String: Any])
        var students = try #require(file["students"] as? [[String: Any]])
        for i in students.indices {
            students[i]["usualSubject"] = nil
            students[i]["pricePerHour"] = nil
        }
        file["students"] = students
        file["format"] = 1

        let target = try emptyContext()
        try LoomyBackup.decode(try JSONSerialization.data(withJSONObject: file)).restore(into: target)
        let restored = try target.fetch(FetchDescriptor<Student>())
        #expect(restored.count == 2)
        #expect(restored.allSatisfy { $0.usualSubject == nil && $0.pricePerHour == nil })
        #expect(restored.reduce(0) { $0 + $1.totalPaid } == Decimal(string: "112.6")!)
    }

    @Test func datesComeBackToTheSameInstant() throws {
        let source = try emptyContext()
        try fill(source)
        let target = try emptyContext()
        try LoomyBackup.decode(try LoomyBackup.make(from: source).encoded()).restore(into: target)
        let before = try source.fetch(FetchDescriptor<Payment>()).map(\.date).sorted()
        let after = try target.fetch(FetchDescriptor<Payment>()).map(\.date).sorted()
        #expect(before == after)
    }

    @Test func restoringReplacesInsteadOfMerging() throws {
        let source = try emptyContext()
        try fill(source)
        let backup = try LoomyBackup.make(from: source)

        let target = try emptyContext()
        target.insert(Student(name: "Someone else"))
        try target.save()
        try backup.restore(into: target)
        try backup.restore(into: target)  // twice: still no duplicates

        #expect(try target.fetch(FetchDescriptor<Student>()).map(\.name).sorted() == ["=Omar", "Lina, \"the star\""])
        #expect(try target.fetchCount(FetchDescriptor<Payment>()) == 3)
        #expect(try target.fetchCount(FetchDescriptor<Attendance>()) == 3)
        #expect(try target.fetchCount(FetchDescriptor<PaymentMethod>()) == 2)
    }

    @Test func aFailedRestoreLeavesTheCurrentDataAlone() throws {
        let source = try emptyContext()
        try fill(source)
        let backup = try LoomyBackup.make(from: source)

        let target = try emptyContext()
        target.insert(Student(name: "Keep me"))
        try target.save()

        #expect(throws: DiskFull.self) { try backup.restore(into: FailingRestoreContext(target)) }
        #expect(try target.fetch(FetchDescriptor<Student>()).map(\.name) == ["Keep me"])
        #expect(try target.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(!target.hasChanges)
    }

    // MARK: - Clear All Data

    @Test func clearingDeletesEveryRecordButKeepsPaymentMethods() throws {
        let context = try emptyContext()
        try fill(context)

        try context.clearAllRecords()

        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Subject>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(try context.fetch(FetchDescriptor<PaymentMethod>()).map(\.name).sorted() == ["Bit", "Cash"])
        #expect(!context.hasChanges)
    }

    @Test func aFailedClearDeletesNothing() throws {
        let context = try emptyContext()
        try fill(context)

        #expect(throws: DiskFull.self) { try FailingRestoreContext(context).clearAllRecords() }
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 3)
        #expect(!context.hasChanges)
    }

    @Test func otherFilesAreRefused() throws {
        #expect(throws: LoomyBackup.Problem.notABackup) { try LoomyBackup.decode(Data("{\"name\":\"x\"}".utf8)) }
        #expect(throws: LoomyBackup.Problem.notABackup) { try LoomyBackup.decode(Data("not json".utf8)) }
        #expect(throws: LoomyBackup.Problem.tooNew) {
            try LoomyBackup.decode(Data("{\"app\":\"Loomy\",\"format\":99}".utf8))
        }
        #expect(throws: LoomyBackup.Problem.damaged) {
            try LoomyBackup.decode(Data("{\"app\":\"Loomy\",\"format\":1}".utf8))
        }
    }

    @Test func aBackupWhoseRecordsDoNotFitIsRefused() throws {
        let source = try emptyContext()
        try fill(source)
        let good = try LoomyBackup.make(from: source)

        var badLink = good
        badLink.payments[0].attendances = [99]
        var badAmount = good
        badAmount.attendances[0].agreedAmount = "lots"
        var badSubject = good
        badSubject.sessions[0].subject = -1
        var badUsualSubject = good
        badUsualSubject.students[0].usualSubject = 99
        var badPrice = good
        badPrice.students[0].pricePerHour = "-5"
        for broken in [badLink, badAmount, badSubject, badUsualSubject, badPrice] {
            #expect(throws: LoomyBackup.Problem.damaged) { try LoomyBackup.decode(try broken.encoded()) }
            #expect(throws: LoomyBackup.Problem.damaged) { try broken.restore(into: try emptyContext()) }
        }
    }

    @Test func theSummaryCountsWhatWillBeRestored() throws {
        let source = try emptyContext()
        try fill(source)
        let summary = try LoomyBackup.make(from: source, now: fixedNow).summary
        #expect(summary == .init(createdAt: fixedNow, students: 2, sessions: 3, payments: 3))
    }

    // MARK: - CSV

    @Test func cellsAreEscapedForSpreadsheets() {
        #expect(CSV.row([.text("plain"), .text("a,b"), .text("say \"hi\""), .text("two\nlines")])
                == "plain,\"a,b\",\"say \"\"hi\"\"\",\"two\nlines\"")
        // Text that would run as a formula is made harmless; numbers are not touched.
        #expect(CSV.row([.text("=SUM(A1)"), .text("+1"), .text("-x"), .text("@me"), .number(-5)])
                == "'=SUM(A1),'+1,'-x,'@me,-5")
        #expect(CSV.row([.number(Decimal(string: "1234.5")!), .number(Decimal(string: "62.456")!), .hours(1.5), .hours(2)])
                == "1234.5,62.46,1.5,2")
    }

    @Test func daysAreInTheUsersTimeZone() throws {
        // 22:30 UTC on the 9th is already the 10th in Israel.
        let date = try Date("2026-12-09T22:30:00Z", strategy: .iso8601)
        #expect(CSV.day(date, timeZone: try #require(TimeZone(identifier: "Asia/Jerusalem"))) == "2026-12-10")
        #expect(CSV.day(date, timeZone: try #require(TimeZone(identifier: "UTC"))) == "2026-12-09")
    }

    @Test func filesOpenCleanlyInExcel() {
        let data = CSV.file(header: ["Name"], rows: [[.text("لينا")]])
        #expect(data.starts(with: [0xEF, 0xBB, 0xBF]))
        #expect(String(decoding: data.dropFirst(3), as: UTF8.self) == "Name\r\nلينا\r\n")
    }

    @Test func theSpreadsheetsShowWhatIsOwedAndPaid() throws {
        let context = try emptyContext()
        try fill(context)
        let export = try CSVExport(context: context, currency: .ils)

        let students = lines(export.students)
        #expect(students[0] == "Name,Phone,Parent,Parent phone,Sessions,Hours,Owed (ILS),Paid (ILS),Balance (ILS),Notes")
        #expect(students.contains("'=Omar,,,,1,2,100,40,-60,"))

        let sessions = lines(export.sessions)
        #expect(sessions.count == 4)
        #expect(sessions[1].hasSuffix(",Math,\"Lina, \"\"the star\"\"\",In person,1.5,62.5,62.5,Paid"))
        #expect(sessions[2].hasSuffix(",Java,\"Lina, \"\"the star\"\"\",Online,1,33.33,10.1,Partly paid"))
        #expect(sessions[3].hasSuffix(",No subject,'=Omar,In person,2,100,40,Partly paid"))

        let payments = lines(export.payments)
        #expect(payments.count == 4)
        #expect(payments.contains { $0.hasSuffix(",'=Omar,40,Not recorded,,") })
        #expect(payments.contains { $0.hasSuffix(",62.5,Cash,\(CSV.day(fixedNow.addingTimeInterval(-86_400 * 3))),for Sunday") })
    }

    private func lines(_ data: Data) -> [String] {
        String(decoding: data.dropFirst(3), as: UTF8.self).components(separatedBy: "\r\n").filter { !$0.isEmpty }
    }

    // MARK: - Statement

    @Test func theStatementAddsUp() throws {
        let context = try emptyContext()
        let (lina, omar) = try fill(context)

        let statement = Statement(student: lina, currency: .ils, now: fixedNow)
        #expect(statement.lines.map(\.price) == [Decimal(string: "62.5")!, Decimal(string: "33.33")!])
        #expect(statement.lines.map(\.paid) == [Decimal(string: "62.5")!, Decimal(string: "10.1")!])
        #expect(statement.totalOwed == Decimal(string: "95.83")!)
        #expect(statement.totalPaid == Decimal(string: "72.6")!)
        #expect(statement.balanceText == "Still to pay: \(Decimal(string: "23.23")!.formatted(currency: .ils))")
        #expect(statement.parentName == "Rana")

        omar.payments.first?.amount = 150
        #expect(Statement(student: omar, currency: .ils).balanceText == "Paid in advance: \(Decimal(50).formatted(currency: .ils))")
        omar.payments.first?.amount = 100
        #expect(Statement(student: omar, currency: .ils).balanceText == "All paid")
    }

    @Test func theFileNameIsSafeForFiles() throws {
        let context = try emptyContext()
        let student = Student(name: "A/B: C?")
        context.insert(student)
        let name = Statement(student: student, currency: .usd, now: fixedNow).fileName
        #expect(!name.contains("/") && !name.contains(":") && !name.contains("?"))
        #expect(name.hasSuffix(CSV.day(fixedNow)))
    }

    @Test func longStatementsSpreadOverPagesWithoutLosingALine() throws {
        let context = try emptyContext()
        let student = Student(name: "Many")
        context.insert(student)
        for day in 0..<70 {
            let session = Session(date: fixedNow.addingTimeInterval(Double(day) * 86_400))
            context.insert(session)
            context.insert(Attendance(student: student, session: session, agreedAmount: 10))
        }
        let statement = Statement(student: student, currency: .ils)
        let pages = statement.pages()
        #expect(pages.count > 1)
        #expect(pages.flatMap { Array($0.lines ?? 0..<0) } == Array(0..<70))
        #expect(pages.filter(\.isLast).count == 1 && pages.last?.isLast == true)

        let pdf = statement.pdf()
        #expect(pdf.starts(with: Data("%PDF".utf8)))
        let document = try #require(CGDataProvider(data: pdf as CFData).flatMap(CGPDFDocument.init))
        #expect(document.numberOfPages == pages.count)
    }

    @Test func aStudentWithNothingYetStillGetsOnePage() throws {
        let context = try emptyContext()
        let student = Student(name: "New")
        context.insert(student)
        let statement = Statement(student: student, currency: .ils)
        #expect(statement.pages().count == 1)
        #expect(statement.balanceText == "All paid")
        #expect(CGDataProvider(data: statement.pdf() as CFData).flatMap(CGPDFDocument.init)?.numberOfPages == 1)
    }
}
