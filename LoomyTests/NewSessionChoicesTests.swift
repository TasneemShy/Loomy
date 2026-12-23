//
//  NewSessionChoicesTests.swift
//  LoomyTests
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct NewSessionChoicesTests {
    let container: ModelContainer
    let context: ModelContext
    let java: Subject
    let math: Subject

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
        java = Subject(name: "Java", offlineSolo: 100)
        math = Subject(name: "Math", offlineSolo: 90)
        context.insert(java)
        context.insert(math)
    }

    private func addStudent(_ name: String) -> Student {
        let student = Student(name: name)
        context.insert(student)
        return student
    }

    @discardableResult
    private func addSession(_ subject: Subject?, daysAgo: Int, hours: Double = 1, online: Bool = false, _ students: [Student]) -> Session {
        let session = Session(date: Date(timeIntervalSinceReferenceDate: 800_000_000 - Double(daysAgo) * 86_400), hours: hours, isOnline: online)
        context.insert(session)
        session.subject = subject
        for student in students {
            context.insert(Attendance(student: student, session: session, agreedAmount: 100))
        }
        return session
    }

    @Test func eachLessonIsOfferedOnceByItsLatestSession() {
        let lina = addStudent("Lina"), omar = addStudent("Omar")
        let old = addSession(java, daysAgo: 9, hours: 1, [lina, omar])
        let latest = addSession(java, daysAgo: 2, hours: 2, [omar, lina])
        let online = addSession(java, daysAgo: 5, online: true, [lina, omar])
        let solo = addSession(java, daysAgo: 1, [lina])
        let other = addSession(math, daysAgo: 7, [lina])
        #expect(SessionRepeats.recent([old, other, online, latest, solo]) == [solo, latest, online, other])
    }

    @Test func sessionsWithNothingToRepeatAreLeftOut() {
        let lina = addStudent("Lina")
        let noSubject = addSession(nil, daysAgo: 1, [lina])
        let empty = addSession(java, daysAgo: 1, [])
        #expect(SessionRepeats.recent([noSubject, empty]).isEmpty)
    }

    @Test func aStudentsPageOffersOnlyTheirSessionsAndTheLimitCountsThose() {
        let lina = addStudent("Lina"), omar = addStudent("Omar")
        let hers = addSession(java, daysAgo: 9, [lina])
        let group = addSession(math, daysAgo: 8, [lina, omar])
        let his = addSession(java, daysAgo: 1, [omar])
        #expect(SessionRepeats.recent([hers, group, his], with: lina, limit: 2) == [group, hers])
        #expect(SessionRepeats.recent([hers, group, his], limit: 2) == [his, group])
    }

    @Test func aRepeatKeepsOnlyPricesSetByHandAndNeverThePayment() throws {
        let lina = addStudent("Lina"), omar = addStudent("Omar")
        let session = addSession(java, daysAgo: 1, [lina, omar])
        let record = try #require(session.attendanceRecords.first { $0.student === lina })
        record.agreedAmount = 62.5
        record.isCustomPrice = true
        SessionPayments.setRecordedAmount(62.5, for: record, in: context)

        let amounts = SessionRepeats.amounts(repeating: session)
        #expect(amounts.count == 2)
        #expect(amounts[lina.persistentModelID]?.price(standard: 120) == 62.5)
        #expect(amounts[omar.persistentModelID]?.price(standard: 120) == 120)
        #expect(amounts.values.allSatisfy { $0.paidAmount(standard: 120) == 0 })
    }

    @Test func recentStudentsComeFirstThenTheRestByName() {
        let zed = addStudent("Zed"), adam = addStudent("Adam"), lina = addStudent("Lina"), omar = addStudent("Omar")
        addSession(java, daysAgo: 5, [lina])
        addSession(java, daysAgo: 1, [omar])
        #expect(StudentChoices.recentFirst([zed, adam, lina, omar]) == [omar, lina, adam, zed])
    }

    @Test func theShortListAlwaysShowsChosenStudents() {
        let students = (1...8).map { addStudent("Student \($0)") }
        let chosen: Set = [students[6].persistentModelID, students[1].persistentModelID]
        #expect(StudentChoices.shown(students, chosen: [], search: " ", showsAll: false) == Array(students[0..<5]))
        #expect(StudentChoices.shown(students, chosen: chosen, search: "", showsAll: false) == [students[6]] + Array(students[0..<5]))
        #expect(StudentChoices.shown(students, chosen: chosen, search: "", showsAll: true) == students)
    }

    @Test func searchLooksThroughEveryoneAndIgnoresSpacesAround() {
        let students = (1...8).map { addStudent("Student \($0)") }
        #expect(StudentChoices.shown(students, chosen: [students[0].persistentModelID], search: "student 8 ", showsAll: false) == [students[7]])
        #expect(StudentChoices.shown(students, chosen: [], search: "nobody", showsAll: false).isEmpty)
    }
}
