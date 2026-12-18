//
//  StaleRecordsTests.swift
//  LoomyTests
//
//  A page left open on a record that Restore or Clear All Data removed (QA check BAK-06).
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct StaleRecordsTests {
    let context: ModelContext
    let lina = Student(name: "Lina")
    let math = Subject(name: "Math")
    let session = Session(date: .now)
    let attendance: Attendance
    let payment = Payment(amount: 40, date: .now)

    init() throws {
        context = ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
        context.insert(lina)
        context.insert(math)
        context.insert(session)
        session.subject = math
        attendance = Attendance(student: lina, session: session, agreedAmount: 90)
        context.insert(attendance)
        context.insert(payment)
        payment.student = lina
        try context.save()
    }

    private var goneFlags: [Bool] {
        [lina.isGone, math.isGone, session.isGone, attendance.isGone, payment.isGone]
    }

    @Test func savedRecordsAreNotGone() throws {
        #expect(goneFlags == Array(repeating: false, count: 5))
        lina.name = "Lina S"
        #expect(!lina.isGone)
    }

    @Test func clearingMakesEveryOpenRecordGone() throws {
        try context.clearAllRecords()
        #expect(goneFlags == Array(repeating: true, count: 5))
    }

    @Test func restoringMakesTheReplacedRecordsGoneButNotTheNewOnes() throws {
        let backup = try LoomyBackup.make(from: context)
        try backup.restore(into: context)

        #expect(goneFlags == Array(repeating: true, count: 5))
        let restored = try #require(try context.fetch(FetchDescriptor<Student>()).first)
        #expect(restored.name == "Lina")
        #expect(!restored.isGone)
    }

    /// Pages listen for the save, so the record must already count as gone when it is announced.
    @Test func recordsAreGoneWhenTheSaveIsAnnounced() throws {
        var flagsSeen: [[Bool]] = []
        let observer = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: context, queue: nil
        ) { _ in MainActor.assumeIsolated { flagsSeen.append(goneFlags) } }
        defer { NotificationCenter.default.removeObserver(observer) }

        try context.clearAllRecords()

        #expect(flagsSeen == [Array(repeating: true, count: 5)])
    }

    @Test func deletingAStudentLeavesTheSessionPageOpen() throws {
        context.delete(lina)
        try context.save()
        #expect(lina.isGone)
        #expect(attendance.isGone)
        #expect(!session.isGone)
    }

    // MARK: - Nothing recorded on a stale page is lost silently

    @Test func aPaymentForAReplacedStudentIsRefused() throws {
        let backup = try LoomyBackup.make(from: context)
        try backup.restore(into: context)

        #expect(throws: PaymentBook.Problem.noStudent) {
            try PaymentBook.record(.init(amount: 33, date: .now), for: lina, in: context)
        }
        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 1)
    }

    @Test func editingAReplacedPaymentIsRefused() throws {
        let backup = try LoomyBackup.make(from: context)
        try backup.restore(into: context)

        #expect(throws: PaymentBook.Problem.noStudent) {
            try PaymentBook.update(payment, with: .init(amount: 33, date: .now))
        }
        #expect(try context.fetch(FetchDescriptor<Payment>()).map(\.amount) == [40])
    }
}
