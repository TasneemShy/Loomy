//
//  StudentDefaultsTests.swift
//  LoomyTests
//
//  A student's usual subject and own price per hour (R8.6, R8.7).
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct StudentDefaultsTests {
    let container: ModelContainer
    let context: ModelContext
    let math: Subject
    let java: Subject
    let lina: Student
    let omar: Student

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
        math = Subject(name: "Math", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)
        java = Subject(name: "Java", offlineSolo: 200, onlineSolo: 180, offlineGroup: 150, onlineGroup: 140)
        lina = Student(name: "Lina", pricePerHour: Decimal(string: "82.5")!)
        omar = Student(name: "Omar")
        [math, java].forEach(context.insert)
        [lina, omar].forEach(context.insert)
        lina.usualSubject = math
        try context.save()
    }

    // MARK: - Own price

    @Test func theOwnPriceReplacesTheSubjectsOnlyInOneToOneLessons() {
        func price(online: Bool = false, students: Int, own: Decimal?) -> Decimal {
            PricingCalculator.sessionPrice(for: math.rates, isOnline: online, studentCount: students, hours: 1.5, ownPricePerHour: own)
        }
        #expect(price(students: 1, own: nil) == 150)
        #expect(price(students: 1, own: Decimal(string: "82.5")!) == Decimal(string: "123.75")!)
        #expect(price(online: true, students: 1, own: Decimal(string: "82.5")!) == Decimal(string: "123.75")!)
        #expect(price(students: 1, own: 0) == 0) // taught for free
        #expect(price(students: 2, own: Decimal(string: "82.5")!) == 90)
    }

    @Test func correctingASavedSessionFollowsTheOwnPrice() throws {
        let session = Session(hours: 2)
        context.insert(session)
        session.subject = math
        SessionChanges.add([lina], to: session, in: context)
        let record = try #require(session.attendanceRecords.first)
        #expect(record.agreedAmount == 165)
        #expect(!record.isCustomPrice)
        #expect(SessionPayments.price(of: record, forHours: 1) == Decimal(string: "82.5")!)

        SessionChanges.add([omar], to: session, in: context)
        #expect(session.attendanceRecords.map(\.agreedAmount) == [120, 120])

        let other = try #require(session.attendanceRecords.first { $0.student === omar })
        SessionChanges.remove(other, in: context)
        try context.save()
        #expect(record.agreedAmount == 165)

        session.hours = 1
        SessionPayments.repriceAttendances(of: session, previousHours: 2)
        #expect(record.agreedAmount == Decimal(string: "82.5")!)
    }

    // MARK: - Usual subject

    @Test func theUsualSubjectIsFilledInAndFollowsTheStudents() {
        omar.usualSubject = java
        #expect(UsualSubject.subject(current: nil, suggested: nil, students: [lina]) === math)
        // A second student does not switch it; the first one leaving does.
        #expect(UsualSubject.subject(current: math, suggested: math, students: [lina, omar]) === math)
        #expect(UsualSubject.subject(current: math, suggested: math, students: [omar]) === java)
        #expect(UsualSubject.subject(current: math, suggested: math, students: []) == nil)
    }

    @Test func aSubjectTheTutorPickedStays() {
        #expect(UsualSubject.subject(current: java, suggested: nil, students: [lina]) === java)
        #expect(UsualSubject.subject(current: java, suggested: math, students: [lina]) === java)
        #expect(UsualSubject.subject(current: java, suggested: math, students: []) === java)
    }

    @Test func studentsWithoutAUsualSubjectLeaveItEmpty() {
        #expect(UsualSubject.subject(current: nil, suggested: nil, students: [omar]) == nil)
        #expect(UsualSubject.subject(current: nil, suggested: nil, students: [omar, lina]) === math)
    }

    @Test func deletingTheSubjectKeepsTheStudentAndTheirPrice() throws {
        context.delete(math)
        try context.save()
        #expect(lina.usualSubject == nil)
        #expect(lina.pricePerHour == Decimal(string: "82.5")!)
    }

    // MARK: - Form

    @Test func theFormReadsAndSavesBoth() throws {
        let us = Locale(identifier: "en_US")
        var draft = StudentDraft(lina, locale: us)
        #expect(draft.usualSubject === math)
        #expect(draft.pricePerHour == "82.5")
        draft.usualSubject = java
        draft.pricePerHour = " 90 "
        draft.applyDetails(to: lina, locale: us)
        #expect(lina.usualSubject === java)
        #expect(lina.pricePerHour == 90)

        draft.usualSubject = nil
        draft.pricePerHour = ""
        draft.applyDetails(to: lina, locale: us)
        #expect(lina.usualSubject == nil && lina.pricePerHour == nil)

        var new = StudentDraft()
        new.name = "Sara"
        new.usualSubject = java
        new.pricePerHour = "0"
        let sara = try #require(new.makeStudent(locale: us))
        #expect(sara.usualSubject === java)
        #expect(sara.pricePerHour == 0)
    }

    @Test(arguments: ["abc", "-5", "1.2.3"])
    func aPriceThatCannotBeReadIsNotSaved(typed: String) {
        let us = Locale(identifier: "en_US")
        var draft = StudentDraft(lina, locale: us)
        draft.pricePerHour = typed
        #expect(!draft.hasValidPrice(locale: us))
        #expect(draft.makeStudent(locale: us) == nil)
        draft.applyDetails(to: lina, locale: us)
        #expect(lina.pricePerHour == Decimal(string: "82.5")!)
    }
}
