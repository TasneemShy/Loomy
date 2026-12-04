import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct BalanceTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try ModelContainer(
            for: Student.self, Subject.self, Session.self, Attendance.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = container.mainContext
    }

    @discardableResult
    private func attend(_ student: Student, hours: Double, online: Bool, agreed: Double, paid: Double) -> Attendance {
        let session = Session(date: .now, hours: hours, isOnline: online)
        context.insert(session)
        let record = Attendance(student: student, session: session, agreedRate: agreed, amountPaid: paid)
        context.insert(record)
        return record
    }

    private func student(_ name: String) -> Student {
        let s = Student(name: name)
        context.insert(s)
        return s
    }

    // MARK: - Attendance

    @Test("Balance is paid minus agreed; negative means the student owes", arguments: [
        (100.0, 100.0, 0.0, true),
        (100.0, 40.0, -60.0, false),
        (100.0, 150.0, 50.0, true),
        (0.0, 0.0, 0.0, true),
    ])
    func attendanceBalance(agreed: Double, paid: Double, balance: Double, fullyPaid: Bool) {
        let record = Attendance(agreedRate: agreed, amountPaid: paid)
        #expect(record.balance == balance)
        #expect(record.isFullyPaid == fullyPaid)
    }

    // MARK: - Student

    @Test func studentTotalsSumAllSessions() throws {
        let sara = student("Sara")
        attend(sara, hours: 1, online: false, agreed: 100, paid: 100)
        attend(sara, hours: 2, online: true, agreed: 160, paid: 60)
        attend(sara, hours: 1.5, online: false, agreed: 150, paid: 200)
        try context.save()

        #expect(sara.totalAgreed == 410)
        #expect(sara.totalPaid == 360)
        #expect(sara.totalBalance == -50)
        #expect(sara.balance == sara.totalBalance)
    }

    @Test func studentWithNoSessionsIsSettled() {
        let new = student("New")
        #expect(new.totalAgreed == 0)
        #expect(new.totalBalance == 0)
        #expect(new.totalHours == 0)
    }

    @Test func hoursAreSplitByOnlineAndInPerson() throws {
        let omar = student("Omar")
        attend(omar, hours: 1, online: false, agreed: 0, paid: 0)
        attend(omar, hours: 2.5, online: true, agreed: 0, paid: 0)
        attend(omar, hours: 0.5, online: false, agreed: 0, paid: 0)
        try context.save()

        #expect(omar.offlineHours == 1.5)
        #expect(omar.onlineHours == 2.5)
        #expect(omar.totalHours == 4)
    }

    @Test func recordWithoutSessionCountsMoneyButNoHours() throws {
        let lina = student("Lina")
        context.insert(Attendance(student: lina, session: nil, agreedRate: 80, amountPaid: 20))
        try context.save()

        #expect(lina.totalBalance == -60)
        #expect(lina.totalHours == 0)
    }

    // MARK: - Collections

    @Test func globalDebtAndExtraOnlyCountTheirOwnSign() throws {
        let owes = student("Owes")
        attend(owes, hours: 1, online: false, agreed: 100, paid: 30)   // -70
        let ahead = student("Ahead")
        attend(ahead, hours: 1, online: false, agreed: 100, paid: 125) // +25
        let settled = student("Settled")
        attend(settled, hours: 1, online: false, agreed: 100, paid: 100)
        try context.save()

        let students = [owes, ahead, settled]
        #expect(students.totalGlobalDebt == 70)
        #expect(students.totalGlobalExtra == 25)
    }

    @Test func earningsTotalsOverAttendance() {
        let records = [
            Attendance(agreedRate: 100, amountPaid: 100),
            Attendance(agreedRate: 80, amountPaid: 0),
            Attendance(agreedRate: 50, amountPaid: 70),
        ]
        #expect(records.totalActualEarnings == 170)
        #expect(records.totalExpectedEarnings == 230)
    }

    // MARK: - Delete rules

    @Test func deletingAStudentDeletesTheirAttendance() throws {
        let gone = student("Gone")
        attend(gone, hours: 1, online: false, agreed: 100, paid: 0)
        try context.save()

        context.delete(gone)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
    }

    @Test func deletingASessionDeletesItsAttendanceButKeepsTheStudent() throws {
        let rami = student("Rami")
        let record = attend(rami, hours: 1, online: false, agreed: 100, paid: 0)
        try context.save()

        context.delete(try #require(record.session))
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
        #expect(rami.totalBalance == 0)
    }

    @Test func deletingASubjectKeepsItsSessions() throws {
        let subject = Subject(name: "Python")
        context.insert(subject)
        let session = Session(date: .now, hours: 1, isOnline: false)
        session.subject = subject
        context.insert(session)
        try context.save()

        context.delete(subject)
        try context.save()

        let sessions = try context.fetch(FetchDescriptor<Session>())
        #expect(sessions.count == 1)
        // Subject declares no inverse to Session, so `.nullify` never runs and the session keeps a dangling
        // reference; reading its properties crashes. Fixed by T2a (fix/subject-delete-crash): remove this wrapper then.
        withKnownIssue("Deleting a subject leaves sessions pointing at the deleted subject (T2a)") {
            #expect(sessions.first?.subject == nil)
        }
    }
}
