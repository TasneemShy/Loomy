import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct BalanceTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
    }

    /// A session for `student` priced `agreed`, with `paid` recorded as a payment for that session.
    @discardableResult
    private func attend(_ student: Student, hours: Double = 1, online: Bool = false, agreed: Decimal, paid: Decimal = 0, daysAgo: Int = 0) -> Attendance {
        let session = Session(date: Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!, hours: hours, isOnline: online)
        context.insert(session)
        let record = Attendance(student: student, session: session, agreedAmount: agreed)
        context.insert(record)
        SessionPayments.setRecordedAmount(paid, for: record, in: context)
        return record
    }

    private func student(_ name: String) -> Student {
        let s = Student(name: name)
        context.insert(s)
        return s
    }

    @discardableResult
    private func pay(_ student: Student, _ amount: Decimal) -> Payment {
        let payment = Payment(amount: amount, student: student)
        context.insert(payment)
        return payment
    }

    // MARK: - Student

    @Test func studentTotalsSumAllSessionsAndPayments() throws {
        let sara = student("Sara")
        attend(sara, agreed: 100, paid: 100)
        attend(sara, hours: 2, online: true, agreed: 160, paid: 60)
        attend(sara, hours: 1.5, agreed: 150, paid: 200)
        try context.save()

        #expect(sara.totalAgreed == 410)
        #expect(sara.totalPaid == 360)
        #expect(sara.balance == -50)
    }

    @Test func studentWithNoSessionsIsSettled() {
        let new = student("New")
        #expect(new.totalAgreed == 0)
        #expect(new.balance == 0)
        #expect(new.totalHours == 0)
    }

    @Test func paymentWithoutASessionIsCredit() throws {
        let lina = student("Lina")
        pay(lina, 50)
        try context.save()

        #expect(lina.balance == 50)
        #expect(lina.allocation.unusedCredit == 50)
    }

    @Test func centsAreKeptExactly() throws {
        let omar = student("Omar")
        attend(omar, agreed: Decimal(string: "0.1")!, paid: Decimal(string: "0.1")!)
        attend(omar, agreed: Decimal(string: "0.2")!, paid: Decimal(string: "0.2")!)
        try context.save()

        #expect(omar.totalAgreed == Decimal(string: "0.3")!)
        #expect(omar.balance == 0)
    }

    @Test func hoursAreSplitByOnlineAndInPerson() throws {
        let omar = student("Omar")
        attend(omar, hours: 1, agreed: 0)
        attend(omar, hours: 2.5, online: true, agreed: 0)
        attend(omar, hours: 0.5, agreed: 0)
        try context.save()

        #expect(omar.offlineHours == 1.5)
        #expect(omar.onlineHours == 2.5)
        #expect(omar.totalHours == 4)
    }

    // MARK: - Session status

    @Test func overpaymentForOneSessionCoversTheOldestUnpaidOne() throws {
        let rami = student("Rami")
        let older = attend(rami, agreed: 100, daysAgo: 10)
        let paidExtra = attend(rami, agreed: 100, paid: 150, daysAgo: 1)
        try context.save()

        #expect(paidExtra.paymentStatus == .paid)
        #expect(older.paymentStatus == .partial(remaining: 50))
        #expect(older.paidAmount == 50)
        #expect(rami.balance == -50)
    }

    @Test func unpaidAndZeroPricedSessions() throws {
        let dana = student("Dana")
        let unpaid = attend(dana, agreed: 80)
        let free = attend(dana, agreed: 0)
        try context.save()

        #expect(unpaid.paymentStatus == .unpaid)
        #expect(!unpaid.isFullyPaid)
        #expect(free.paymentStatus == .paid)
    }

    // MARK: - Recorded amount ("Paid" field)

    @Test func editingThePaidFieldUpdatesOneLinkedPayment() throws {
        let sara = student("Sara")
        let record = attend(sara, agreed: 100, paid: 40)
        try context.save()

        SessionPayments.setRecordedAmount(70, for: record, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 1)
        #expect(SessionPayments.recordedAmount(for: record) == 70)

        SessionPayments.setRecordedAmount(0, for: record, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(sara.balance == -100)
    }

    @Test func aPaymentSharedWithAnotherSessionIsNotEditedFromOneSession() throws {
        let sara = student("Sara")
        let first = attend(sara, agreed: 100)
        let second = attend(sara, agreed: 100)
        let shared = pay(sara, 200)
        shared.attendances = [first, second]
        try context.save()

        #expect(!SessionPayments.canEditRecordedAmount(for: first))
        #expect(!SessionPayments.setRecordedAmount(10, for: first, in: context))
        #expect(shared.amount == 200)
    }

    @Test func thePaidFieldShowsMoneyFromAGeneralPayment() throws {
        let lina = student("Lina")
        let record = attend(lina, agreed: 100)
        pay(lina, 60)
        try context.save()

        #expect(SessionPayments.recordedAmount(for: record) == 0)
        #expect(SessionPayments.paidAmount(for: record) == 60)

        // Typing 100 adds only the missing 40, so nothing is counted twice.
        let others = SessionPayments.paidByOtherPayments(for: record, price: 100)
        SessionPayments.setRecordedAmount(100 - others, for: record, in: context)
        try context.save()
        #expect(lina.totalPaid == 100)
        #expect(SessionPayments.paidAmount(for: record) == 100)
        #expect(record.isFullyPaid)
    }

    @Test func thePaidFieldShowsThisSessionsPartOfASharedPayment() throws {
        let adam = student("Adam")
        let first = attend(adam, agreed: 45, daysAgo: 3)
        let second = attend(adam, agreed: 70, daysAgo: 1)
        pay(adam, 100).attendances = [first, second]
        try context.save()

        #expect(SessionPayments.paidAmount(for: first) == 45)
        #expect(SessionPayments.paidAmount(for: second) == 55)
    }

    @Test func thePaidFieldKeepsAnOverpaymentMadeForThisSession() throws {
        let rami = student("Rami")
        let record = attend(rami, agreed: 100, paid: 150)
        try context.save()

        #expect(SessionPayments.paidAmount(for: record) == 150)
        #expect(SessionPayments.paidByOtherPayments(for: record, price: 100) == 0)
    }

    /// Raising the price in the same edit lets unused credit cover more, which must not be recorded again.
    @Test func otherPaymentsFollowAnEditedPrice() throws {
        let dana = student("Dana")
        let record = attend(dana, agreed: 100)
        pay(dana, 150)
        try context.save()

        #expect(SessionPayments.paidByOtherPayments(for: record, price: 100) == 100)
        #expect(SessionPayments.paidByOtherPayments(for: record, price: 200) == 150)
        #expect(SessionPayments.paidByOtherPayments(for: record, price: 80) == 80)
    }

    // MARK: - Re-pricing

    @Test func changingHoursRepricesStandardPricesAndScalesCustomOnes() throws {
        let java = Subject(name: "Java", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)
        context.insert(java)
        let session = Session(hours: 2, isOnline: false)
        session.subject = java
        context.insert(session)
        let standard = Attendance(student: student("A"), session: session, agreedAmount: 120)
        let custom = Attendance(student: student("B"), session: session, agreedAmount: 100, isCustomPrice: true)
        [standard, custom].forEach(context.insert)
        try context.save()

        session.hours = 3
        SessionPayments.repriceAttendances(of: session, previousHours: 2)

        #expect(standard.agreedAmount == 180) // group offline 60 × 3
        #expect(custom.agreedAmount == 150)   // keeps its 50/h deal
    }

    // MARK: - Collections

    @Test func globalDebtAndExtraOnlyCountTheirOwnSign() throws {
        let owes = student("Owes")
        attend(owes, agreed: 100, paid: 30)   // -70
        let ahead = student("Ahead")
        attend(ahead, agreed: 100, paid: 125) // +25
        let settled = student("Settled")
        attend(settled, agreed: 100, paid: 100)
        try context.save()

        let students = [owes, ahead, settled]
        #expect(students.totalGlobalDebt == 70)
        #expect(students.totalGlobalExtra == 25)
    }

    @Test func earningsTotals() throws {
        let sara = student("Sara")
        attend(sara, agreed: 100, paid: 100)
        attend(sara, agreed: 80)
        attend(sara, agreed: 50, paid: 70)
        try context.save()

        #expect(try context.fetch(FetchDescriptor<Payment>()).totalReceived == 170)
        #expect(sara.attendanceRecords.totalExpectedEarnings == 230)
    }

    // MARK: - Delete rules

    @Test func deletingAStudentDeletesTheirAttendanceAndPayments() throws {
        let gone = student("Gone")
        attend(gone, agreed: 100, paid: 40)
        pay(gone, 10)
        try context.save()

        context.delete(gone)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Session>()) == 1)
    }

    /// A session deleted by mistake takes the money recorded for it along, as before payments existed.
    @Test func deletingASessionDeletesThePaymentsMadeOnlyForIt() throws {
        let rami = student("Rami")
        let record = attend(rami, agreed: 100, paid: 40)
        try context.save()

        SessionPayments.delete(try #require(record.session), in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
        #expect(rami.balance == 0)
    }

    @Test func deletingASessionKeepsPaymentsThatAlsoCoverOtherSessionsAndGeneralCredit() throws {
        let rami = student("Rami")
        let deleted = attend(rami, agreed: 100)
        let kept = attend(rami, agreed: 100)
        let shared = pay(rami, 150)
        shared.attendances = [deleted, kept]
        pay(rami, 20) // general credit, not linked
        try context.save()

        SessionPayments.delete(try #require(deleted.session), in: context)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Payment>()) == 2)
        #expect(shared.attendances.count == 1)
        #expect(rami.balance == 70)
    }

    @Test func changingASessionDateMovesItsOwnPayments() throws {
        let rami = student("Rami")
        let record = attend(rami, agreed: 100, paid: 40, daysAgo: 30)
        try context.save()
        let session = try #require(record.session)

        session.date = .now
        SessionPayments.sessionDateChanged(session)

        #expect(record.payments.first?.date == session.date)
    }

    @Test("Custom price detection tolerates V2's whole-number rounding", arguments: [
        ("62.55", "62.55", false), ("63", "62.55", false), ("62", "62.55", true), ("90", "100", true),
    ])
    func customPriceDetection(price: String, standard: String, custom: Bool) {
        #expect(SessionPayments.isCustom(Decimal(string: price)!, standard: Decimal(string: standard)!) == custom)
        #expect(SessionPayments.isCustom(Decimal(string: price)!, standard: nil))
    }

    @Test func priceForNewHoursFollowsRatesOrKeepsTheCustomRate() throws {
        let java = Subject(name: "Java", offlineSolo: 100, onlineSolo: 80, offlineGroup: 60, onlineGroup: 50)
        context.insert(java)
        let session = Session(hours: 2, isOnline: false)
        session.subject = java
        context.insert(session)
        let record = Attendance(student: student("A"), session: session, agreedAmount: 200)
        context.insert(record)

        #expect(SessionPayments.price(of: record, forHours: 3) == 300)
        record.isCustomPrice = true
        record.agreedAmount = 150
        #expect(SessionPayments.price(of: record, forHours: 3) == 225)
    }

    @Test func deletingAPaymentMethodKeepsItsPayments() throws {
        let method = PaymentMethod(name: "Bit", systemImage: "iphone", kindRaw: "wallet", sortOrder: 0)
        context.insert(method)
        let sara = student("Sara")
        let payment = pay(sara, 30)
        payment.method = method
        try context.save()

        context.delete(method)
        try context.save()

        #expect(payment.method == nil)
        #expect(sara.totalPaid == 30)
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
        #expect(sessions.first?.subject == nil)
        #expect(try context.fetchCount(FetchDescriptor<Subject>()) == 0)
    }
}
