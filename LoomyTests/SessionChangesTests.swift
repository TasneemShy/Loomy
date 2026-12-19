//
//  SessionChangesTests.swift
//  LoomyTests
//
//  Correcting a saved session never loses money or a price that was set by hand.
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct SessionChangesTests {
    let container: ModelContainer
    let context: ModelContext
    let math: Subject
    let java: Subject
    let session: Session

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
        math = Subject(name: "Math", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)
        java = Subject(name: "Java", offlineSolo: 200, onlineSolo: 180, offlineGroup: 150, onlineGroup: 140)
        session = Session(hours: 2)
        context.insert(math)
        context.insert(java)
        context.insert(session)
        session.subject = math
    }

    private func student(_ name: String) -> Student {
        let student = Student(name: name)
        context.insert(student)
        return student
    }

    private func record(_ student: Student) throws -> Attendance {
        try #require(session.attendanceRecords.first { $0.student === student })
    }

    private func price(_ student: Student) throws -> Decimal { try record(student).agreedAmount }

    // MARK: - Subject

    @Test func anotherSubjectBringsItsPricesButKeepsTheOnesSetByHand() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina, omar], to: session, in: context)
        let deal = try record(omar)
        deal.agreedAmount = 90
        deal.isCustomPrice = true

        SessionChanges.setSubject(java, of: session)
        try context.save()

        #expect(session.subject === java)
        #expect(try price(lina) == 300)
        #expect(try price(omar) == 90)
    }

    @Test func namingTheSubjectOfAnOldSessionKeepsWhatWasAgreed() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina], to: session, in: context)
        session.subject = nil
        SessionChanges.add([omar], to: session, in: context)
        #expect(try price(lina) == 200)
        #expect(try price(omar) == 0)

        SessionChanges.setSubject(java, of: session)
        #expect(try price(lina) == 200)
        #expect(try price(omar) == 300) // never had a price

        // And a later change of hours scales it instead of switching to Java's price.
        session.hours = 1
        SessionPayments.repriceAttendances(of: session, previousHours: 2)
        #expect(try price(lina) == 100)
    }

    @Test func choosingTheSameSubjectChangesNothing() throws {
        let lina = student("Lina")
        SessionChanges.add([lina], to: session, in: context)
        math.offlineSoloRate = 500
        SessionChanges.setSubject(math, of: session)
        #expect(try price(lina) == 200)
    }

    // MARK: - Adding

    @Test func addingASecondStudentMakesItAGroupForBoth() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina], to: session, in: context)
        #expect(try price(lina) == 200)

        SessionChanges.add([omar], to: session, in: context)
        try context.save()

        #expect(session.attendanceRecords.count == 2)
        #expect(try price(lina) == 120)
        #expect(try price(omar) == 120)
        #expect(lina.balance == -120)
    }

    @Test func aThirdStudentLeavesTheOthersPricesAlone() throws {
        let lina = student("Lina"), omar = student("Omar"), sara = student("Sara")
        SessionChanges.add([lina, omar], to: session, in: context)
        math.offlineGroupRate = 70 // a new rate since then

        SessionChanges.add([sara], to: session, in: context)

        #expect(try price(lina) == 120)
        #expect(try price(omar) == 120)
        #expect(try price(sara) == 140)
    }

    @Test func aStudentIsNeverAddedTwice() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina], to: session, in: context)
        #expect(SessionChanges.studentsToAdd(to: session, from: [omar, lina]).map(\.name) == ["Omar"])

        SessionChanges.add([lina, omar], to: session, in: context)
        #expect(session.attendanceRecords.count == 2)
    }

    // MARK: - Removing

    @Test func removingKeepsTheMoneyAndReturnsTheOtherToTheSoloPrice() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina, omar], to: session, in: context)
        SessionPayments.setRecordedAmount(120, for: try record(lina), in: context)
        try context.save()

        SessionChanges.remove(try record(lina), in: context)
        try context.save()

        #expect(session.attendanceRecords.map { $0.student?.name } == ["Omar"])
        #expect(try price(omar) == 200)
        #expect(lina.attendanceRecords.isEmpty)
        #expect(lina.balance == 120)
        #expect(lina.payments.first?.attendances.isEmpty == true)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 1)
    }

    /// Solo to group and back: a price set by hand comes through both.
    @Test func swappingAStudentKeepsAPriceSetByHand() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina], to: session, in: context)
        let deal = try record(lina)
        deal.agreedAmount = 170
        deal.isCustomPrice = true

        SessionChanges.add([omar], to: session, in: context)
        #expect(try price(lina) == 170)
        SessionChanges.remove(try record(omar), in: context)
        #expect(try price(lina) == 170)
    }

    @Test func aPaymentForTwoSessionsStaysOnTheOther() throws {
        let lina = student("Lina")
        SessionChanges.add([lina], to: session, in: context)
        let other = Session(hours: 1)
        context.insert(other)
        other.subject = math
        SessionChanges.add([lina], to: other, in: context)
        let payment = Payment(amount: 300, student: lina)
        context.insert(payment)
        payment.attendances = lina.attendanceRecords
        try context.save()

        SessionChanges.remove(try record(lina), in: context)
        try context.save()

        #expect(payment.attendances.map { $0.session === other } == [true])
        #expect(lina.balance == 200)
    }

    // MARK: - Deleting

    /// The question before deleting names this amount.
    @Test func deletingTakesOnlyThePaymentsMadeForTheSession() throws {
        let lina = student("Lina"), omar = student("Omar")
        SessionChanges.add([lina, omar], to: session, in: context)
        SessionPayments.setRecordedAmount(50, for: try record(lina), in: context)
        context.insert(Payment(amount: 20, student: omar)) // credit

        #expect(SessionPayments.paymentsDeleted(with: session).map(\.amount) == [50])
    }
}
