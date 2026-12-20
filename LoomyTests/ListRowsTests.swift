//
//  ListRowsTests.swift
//  LoomyTests
//
//  Swiping a row deletes that row's session or student, whatever the list is filtered, sorted or grouped by.
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct ListRowsTests {
    let container: ModelContainer
    let context: ModelContext
    let today = Calendar.current.startOfDay(for: .now)

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
    }

    private var yesterday: Date { Calendar.current.date(byAdding: .day, value: -1, to: today)! }

    /// A session in `subject` for a student, priced 100, with `paid` recorded as a payment made only for it.
    private func addSession(_ subject: String, on day: Date, hour: Int, online: Bool = false, student: Student? = nil, paid: Decimal = 100) {
        let session = Session(date: Calendar.current.date(byAdding: .hour, value: hour, to: day)!, isOnline: online)
        context.insert(session)
        let newSubject = Subject(name: subject)
        context.insert(newSubject)
        session.subject = newSubject
        let student = student ?? addStudent("\(subject) student")
        let record = Attendance(student: student, session: session, agreedAmount: 100, isCustomPrice: true)
        context.insert(record)
        SessionPayments.setRecordedAmount(paid, for: record, in: context)
    }

    @discardableResult
    private func addStudent(_ name: String) -> Student {
        let student = Student(name: name)
        context.insert(student)
        return student
    }

    /// Whatever order the sessions are stored in, so the level badge is the same on every launch.
    @Test(arguments: [["Java", "Math"], ["Math", "Java"]])
    func latestSubjectIsStableWhenSessionsShareATime(order: [String]) {
        let student = addStudent("Dana")
        addSession("Art", on: yesterday, hour: 9, student: student)
        for subject in order { addSession(subject, on: today, hour: 9, student: student) }
        #expect(StudentRows.latestSubject(of: student)?.name == "Java")

        addSession("Zoology", on: today, hour: 10, student: student)
        #expect(StudentRows.latestSubject(of: student)?.name == "Zoology")
        #expect(StudentRows.latestSubject(of: addStudent("New")) == nil)
    }

    // The same order as the views' queries.

    private func allSessions() throws -> [Session] {
        try context.fetch(FetchDescriptor<Session>(sortBy: [SortDescriptor(\.date, order: .reverse)]))
    }

    private func allStudents() throws -> [Student] {
        try context.fetch(FetchDescriptor<Student>(sortBy: [SortDescriptor(\.name)]))
    }

    private func subjectNames() throws -> [String] {
        try allSessions().compactMap { $0.subject?.name }
    }

    private func studentNames() throws -> [String] {
        try allStudents().map(\.name)
    }

    // MARK: - Sessions

    /// Two sessions today (the newest in the app), three yesterday.
    private func addTwoDays() throws {
        addSession("Physics", on: today, hour: 12)
        addSession("History", on: today, hour: 9)
        addSession("Zoology", on: yesterday, hour: 15)
        addSession("Algebra", on: yesterday, hour: 12, online: true)
        addSession("Math", on: yesterday, hour: 10)
        try context.save()
    }

    @Test func deletingOnAnOlderDayLeavesTheNewestSessionAndItsPayment() throws {
        try addTwoDays()
        let rows = SessionRows.rows(of: try allSessions(), on: yesterday, sortedBy: .date)
        #expect(rows.map { $0.subject?.name } == ["Zoology", "Algebra", "Math"])

        SessionPayments.delete(rows[0], in: context)
        try context.save()

        #expect(try subjectNames() == ["Physics", "History", "Algebra", "Math"])
        let payers = try context.fetch(FetchDescriptor<Payment>()).compactMap { $0.student?.name }
        #expect(payers.sorted() == ["Algebra student", "History student", "Math student", "Physics student"])
    }

    @Test(arguments: [
        (SessionSortOption.subject, ["Algebra", "Math", "Zoology"]),
        (.online, ["Zoology", "Math", "Algebra"]),
    ])
    func deletingOnAReSortedDayDeletesTheRowShown(option: SessionSortOption, shown: [String]) throws {
        try addTwoDays()
        let rows = SessionRows.rows(of: try allSessions(), on: yesterday, sortedBy: option)
        #expect(rows.map { $0.subject?.name } == shown)

        SessionPayments.delete(rows[1], in: context)
        try context.save()

        #expect(try Set(subjectNames()) == Set(["Physics", "History", "Zoology", "Algebra", "Math"]).subtracting([shown[1]]))
    }

    // MARK: - Students

    /// By name: Adam, Amal, Basil, Omar. By debt: Omar, Basil, Adam, Amal. By latest session: Amal, Omar, Adam, Basil.
    private func addFourStudents() throws {
        let basil = addStudent("Basil"), omar = addStudent("Omar"), amal = addStudent("Amal"), adam = addStudent("Adam")
        addSession("Math", on: today, hour: 12, student: amal, paid: 100)
        addSession("Math", on: today, hour: 10, student: omar, paid: 0)
        addSession("Math", on: today, hour: 8, student: adam, paid: 80)
        addSession("Math", on: yesterday, hour: 12, student: basil, paid: 50)
        try context.save()
    }

    @Test func deletingASearchResultDeletesThatStudent() throws {
        try addFourStudents()
        let rows = StudentRows.rows(of: try allStudents(), matching: "oma", sortedBy: .name)
        #expect(rows.map(\.name) == ["Omar"])

        StudentRows.delete(at: [0], from: rows, in: context)
        try context.save()

        #expect(try studentNames() == ["Adam", "Amal", "Basil"])
        // The others keep their attendance and payments.
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 3)
        #expect(try context.fetch(FetchDescriptor<Payment>()).reduce(0) { $0 + $1.amount } == 230)
    }

    @Test(arguments: [
        (SortOption.debt, ["Omar", "Basil", "Adam", "Amal"]),
        (.recent, ["Amal", "Omar", "Adam", "Basil"]),
    ])
    func deletingInASortedListDeletesTheRowShown(option: SortOption, shown: [String]) throws {
        try addFourStudents()
        let rows = StudentRows.rows(of: try allStudents(), matching: "", sortedBy: option)
        #expect(rows.map(\.name) == shown)

        StudentRows.delete(at: [0], from: rows, in: context)
        try context.save()

        #expect(try studentNames() == shown.dropFirst().sorted())
    }

    @Test func deletingTheSecondStudentUnderALetterDeletesOnlyThatOne() throws {
        for name in ["Adam", "Bana", "Basil", "Omar"] { addStudent(name) }
        try context.save()
        let sections = StudentRows.sections(of: StudentRows.rows(of: try allStudents(), matching: "", sortedBy: .name))
        #expect(sections.map(\.key) == ["A", "B", "O"])

        StudentRows.delete(at: [1], from: sections[1].value, in: context)
        try context.save()

        #expect(try studentNames() == ["Adam", "Bana", "Omar"])
    }

    // iOS leaves an invisible direction mark in a field after the Arabic or Hebrew keyboard is used.
    @Test func searchIgnoresInvisibleDirectionMarks() {
        let students = [Student(name: "Sara Haddad"), Student(name: "\u{200F}Omar Khalil"), Student(name: "سارة")]
        func names(_ search: String) -> [String] {
            StudentRows.rows(of: students, matching: search, sortedBy: .name).map(\.name)
        }
        #expect(names("\u{200F}sar") == ["Sara Haddad"])
        #expect(names("s\u{200E}ar") == ["Sara Haddad"])
        #expect(names("omar") == ["\u{200F}Omar Khalil"])
        #expect(names("\u{200F}سار") == ["سارة"])
        #expect(names("\u{200F}").count == 3)
        #expect(names("zz").isEmpty)
    }
}
