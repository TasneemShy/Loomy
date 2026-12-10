//
//  PersistenceTests.swift
//  LoomyTests
//
//  R3.4: a failed save is shown and never leaves half-done data behind.
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

private struct DiskFull: Error {}

/// A context whose save can be made to fail.
private final class FakeContext: SavingContext {
    var hasChanges = true
    var failsToSave = false
    private(set) var saves = 0
    private(set) var rollbacks = 0

    func save() throws {
        saves += 1
        if failsToSave { throw DiskFull() }
        hasChanges = false
    }

    func rollback() {
        rollbacks += 1
        hasChanges = false
    }
}

/// A real SwiftData context whose save always fails, to see what a failure leaves behind.
private final class FailingContext: SavingContext {
    let real: ModelContext
    init(_ real: ModelContext) { self.real = real }
    var hasChanges: Bool { real.hasChanges }
    func save() throws { throw DiskFull() }
    func rollback() { real.rollback() }
}

@MainActor
struct PersistenceTests {
    // MARK: - Whole actions

    @Test func aSuccessfulActionIsSavedAndKept() throws {
        let context = FakeContext()
        try Persistence.saveAction(context)
        #expect(context.saves == 1)
        #expect(context.rollbacks == 0)
    }

    @Test func aFailedActionIsUndoneAndReported() {
        let context = FakeContext()
        context.failsToSave = true
        #expect(throws: DiskFull.self) { try Persistence.saveAction(context) }
        #expect(context.rollbacks == 1)
        #expect(!context.hasChanges)
    }

    /// A failed "new student" must not stay in memory: autosave would write it later,
    /// and pressing Save again would add a second copy.
    @Test func aFailedNewStudentLeavesNothingBehind() throws {
        let container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        let context = container.mainContext
        context.insert(Student(name: "Lina"))

        #expect(throws: DiskFull.self) { try Persistence.saveAction(FailingContext(context)) }

        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 0)
        #expect(!context.hasChanges)

        // Trying again (this time it works) gives exactly one student.
        context.insert(Student(name: "Lina"))
        try Persistence.saveAction(context)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
    }

    @Test func aFailedDeleteBringsTheItemBack() throws {
        let container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        let context = container.mainContext
        let lina = Student(name: "Lina")
        context.insert(lina)
        try context.save()

        context.delete(lina)
        let reporter = SaveErrorReporter()
        let saved = reporter.saveAction(FailingContext(context), failure: "Couldn't delete the student.")

        #expect(!saved)
        #expect(try context.fetch(FetchDescriptor<Student>()).map(\.name) == ["Lina"])
        #expect(reporter.message?.hasPrefix("Couldn't delete the student.") == true)
    }

    // MARK: - The reporter

    @Test func theReporterStaysQuietWhenSavingWorks() {
        let reporter = SaveErrorReporter()
        #expect(reporter.saveAction(FakeContext(), failure: "x"))
        #expect(reporter.saveEdits(FakeContext(), failure: "x"))
        #expect(reporter.message == nil)
    }

    @Test func editsThatFailToSaveStayAndAreReported() {
        let context = FakeContext()
        context.failsToSave = true
        let reporter = SaveErrorReporter()

        #expect(!reporter.saveEdits(context, failure: "Couldn't save your changes to the subject."))

        #expect(context.rollbacks == 0)  // what was typed is kept, to be saved next time
        #expect(context.hasChanges)
        #expect(reporter.message?.hasPrefix("Couldn't save your changes to the subject.") == true)

        reporter.dismiss()
        #expect(reporter.message == nil)

        context.failsToSave = false
        #expect(reporter.saveEdits(context, failure: "x"))
        #expect(!context.hasChanges)
    }

    @Test func nothingToSaveMeansNoSave() {
        let context = FakeContext()
        context.hasChanges = false
        #expect(SaveErrorReporter().saveEdits(context, failure: "x"))
        #expect(context.saves == 0)
    }
}
