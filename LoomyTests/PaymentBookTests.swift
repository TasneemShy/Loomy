import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct PaymentBookTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
    }

    private func student(_ name: String = "Lina") -> Student {
        let student = Student(name: name)
        context.insert(student)
        return student
    }

    @discardableResult
    private func attend(_ student: Student, agreed: Decimal, daysAgo: Int) -> Attendance {
        let session = Session(date: Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!)
        context.insert(session)
        let record = Attendance(student: student, session: session, agreedAmount: agreed)
        context.insert(record)
        return record
    }

    private func method(_ name: String) -> PaymentMethod {
        let method = PaymentMethod(name: name, systemImage: "banknote", kindRaw: "cash", sortOrder: 0)
        context.insert(method)
        return method
    }

    // MARK: - Recording

    @Test func recordsAPaymentForChosenSessions() throws {
        let lina = student()
        let math = attend(lina, agreed: 90, daysAgo: 5)
        let java = attend(lina, agreed: 105, daysAgo: 1)
        let bit = method("Bit")

        let payment = try PaymentBook.record(
            .init(amount: 90, date: .now, note: "  for Math  ", method: bit, sessions: [math]), for: lina, in: context)

        #expect(payment.student === lina)
        #expect(payment.method === bit)
        #expect(payment.note == "for Math")
        #expect(payment.attendances.map(\.persistentModelID) == [math.persistentModelID])
        #expect(math.paymentStatus == .paid)
        #expect(java.paymentStatus == .unpaid)
        #expect(lina.balance == -105)
    }

    @Test func paymentWithoutSessionsGoesToTheOldestDebtFirst() throws {
        let lina = student()
        let older = attend(lina, agreed: 90, daysAgo: 5)
        let newer = attend(lina, agreed: 105, daysAgo: 1)

        try PaymentBook.record(.init(amount: 100, date: .now), for: lina, in: context)

        #expect(older.paymentStatus == .paid)
        #expect(newer.paymentStatus == .partial(remaining: 95))
    }

    @Test(arguments: [Decimal(0), -5, Decimal(string: "0.004")!])
    func refusesAmountsThatAreNotPositive(amount: Decimal) {
        let lina = student()
        #expect(throws: PaymentBook.Problem.amountNotPositive) {
            try PaymentBook.record(.init(amount: amount, date: .now), for: lina, in: context)
        }
        #expect(lina.payments.isEmpty)
    }

    @Test func roundsToCents() throws {
        let lina = student()
        let payment = try PaymentBook.record(.init(amount: Decimal(string: "62.505")!, date: .now), for: lina, in: context)
        #expect(payment.amount == Decimal(string: "62.51"))
    }

    @Test func refusesSessionsOfAnotherStudent() throws {
        let lina = student("Lina")
        let omar = student("Omar")
        let omarsSession = attend(omar, agreed: 80, daysAgo: 2)

        #expect(throws: PaymentBook.Problem.sessionOfAnotherStudent) {
            try PaymentBook.record(.init(amount: 80, date: .now, sessions: [omarsSession]), for: lina, in: context)
        }
        #expect(lina.payments.isEmpty)

        let payment = try PaymentBook.record(.init(amount: 80, date: .now), for: lina, in: context)
        #expect(throws: PaymentBook.Problem.sessionOfAnotherStudent) {
            try PaymentBook.update(payment, with: .init(amount: 80, date: .now, sessions: [omarsSession]))
        }
        #expect(payment.attendances.isEmpty)
    }

    // MARK: - Editing and deleting (always allowed, Q3)

    @Test func editsEverythingAboutAnOldPayment() throws {
        let lina = student()
        let math = attend(lina, agreed: 90, daysAgo: 60)
        let cash = method("Cash")
        let bit = method("Bit")
        let payment = try PaymentBook.record(.init(amount: 50, date: .distantPast, method: cash), for: lina, in: context)

        try PaymentBook.update(payment, with: .init(amount: 90, date: .now, note: "fixed", method: bit, sessions: [math]))

        #expect(payment.amount == 90)
        #expect(payment.method === bit)
        #expect(payment.note == "fixed")
        #expect(payment.attendances.count == 1)
        #expect(math.paymentStatus == .paid)
        #expect(cash.payments.isEmpty)
    }

    @Test func aFailedEditChangesNothing() throws {
        let lina = student()
        let payment = try PaymentBook.record(.init(amount: 50, date: .now, note: "a"), for: lina, in: context)

        #expect(throws: PaymentBook.Problem.amountNotPositive) {
            try PaymentBook.update(payment, with: .init(amount: 0, date: .now, note: "b"))
        }
        #expect(payment.amount == 50)
        #expect(payment.note == "a")
    }

    @Test func deletingAPaymentKeepsItsSessionsAndMethod() throws {
        let lina = student()
        let math = attend(lina, agreed: 90, daysAgo: 5)
        let cash = method("Cash")
        let payment = try PaymentBook.record(.init(amount: 90, date: .now, method: cash, sessions: [math]), for: lina, in: context)
        try context.save()

        PaymentBook.delete(payment, in: context)
        try context.save()

        #expect(lina.payments.isEmpty)
        #expect(math.payments.isEmpty)
        #expect(math.paymentStatus == .unpaid)
        #expect(try context.fetchCount(FetchDescriptor<PaymentMethod>()) == 1)
    }

    // MARK: - Choosing sessions

    @Test func offersUnpaidSessionsOldestFirstPlusTheOnesAlreadyLinked() throws {
        let lina = student()
        let paidOff = attend(lina, agreed: 90, daysAgo: 10)
        let newer = attend(lina, agreed: 105, daysAgo: 1)
        let older = attend(lina, agreed: 40, daysAgo: 5)
        let payment = try PaymentBook.record(.init(amount: 90, date: .now, sessions: [paidOff]), for: lina, in: context)

        let ids = { (records: [Attendance]) in records.map(\.persistentModelID) }
        #expect(ids(PaymentBook.linkableSessions(of: lina)) == ids([older, newer]))
        #expect(ids(PaymentBook.linkableSessions(of: lina, editing: payment)) == ids([paidOff, older, newer]))
    }

    /// A general-credit payment that happens to pay off Math must still offer Math when edited,
    /// and pre-fill what Math costs without that payment's own money.
    @Test func editingAPaymentLooksAtSessionsAsIfItWereNotThere() throws {
        let lina = student()
        let math = attend(lina, agreed: 90, daysAgo: 5)
        let credit = try PaymentBook.record(.init(amount: 90, date: .now), for: lina, in: context)
        #expect(math.paymentStatus == .paid)

        let offered = PaymentBook.linkableSessions(of: lina, editing: credit)
        #expect(offered.map(\.persistentModelID) == [math.persistentModelID])
        #expect(PaymentBook.remaining(on: [math], of: lina, editing: credit) == 90)
        #expect(PaymentBook.remaining(on: [math], of: lina) == 0)

        try PaymentBook.update(credit, with: .init(amount: 90, date: .now, sessions: offered))
        #expect(credit.attendances.count == 1)
        #expect(math.paymentStatus == .paid)
    }

    @Test func remainingCountsOnlyWhatIsStillOwed() throws {
        let lina = student()
        let math = attend(lina, agreed: 90, daysAgo: 5)
        let java = attend(lina, agreed: 105, daysAgo: 1)
        try PaymentBook.record(.init(amount: 40, date: .now, sessions: [math]), for: lina, in: context)

        #expect(PaymentBook.remaining(on: [math, java], of: lina) == 155)
        #expect(PaymentBook.remaining(on: [], of: lina) == 0)
    }
}

@MainActor
struct PaymentMethodListTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: true)
        context = container.mainContext
    }

    private var all: [PaymentMethod] { (try? context.fetch(FetchDescriptor<PaymentMethod>())) ?? [] }
    private var activeNames: [String] { PaymentMethodList.active(all).map(\.name) }

    @Test func startsWithTheDefaultsInOrder() {
        #expect(activeNames == ["Cash", "PayPal", "Bank transfer"])
    }

    @Test func addsAtTheEndWithTheKindsIcon() throws {
        let card = try PaymentMethodList.add(name: "  Visa ", kind: .card, existing: all, in: context)
        #expect(card.name == "Visa")
        #expect(card.systemImage == "creditcard")
        #expect(activeNames.last == "Visa")
    }

    @Test(arguments: ["", "   ", "\n"])
    func refusesEmptyNames(name: String) {
        #expect(throws: PaymentMethodList.Problem.emptyName) {
            try PaymentMethodList.add(name: name, kind: .other, existing: all, in: context)
        }
        #expect(all.count == 3)
    }

    @Test(arguments: ["cash", "PAYPAL", "Páypal", " Bank transfer "])
    func refusesTakenNames(name: String) {
        #expect(throws: PaymentMethodList.Problem.duplicateName) {
            try PaymentMethodList.add(name: name, kind: .other, existing: all, in: context)
        }
        #expect(all.count == 3)
    }

    @Test func renamingKeepsTheSameRowAndAllowsChangingOnlyCase() throws {
        let payPal = try #require(all.first { $0.name == "PayPal" })
        try PaymentMethodList.edit(payPal, name: "PAYPAL", kind: .wallet, existing: all)
        #expect(payPal.name == "PAYPAL")
        #expect(payPal.systemImage == "p.circle")

        try PaymentMethodList.edit(payPal, name: "PayPal card", kind: .card, existing: all)
        #expect(payPal.name == "PayPal card")
        #expect(payPal.systemImage == "creditcard")
        #expect(throws: PaymentMethodList.Problem.duplicateName) {
            try PaymentMethodList.edit(payPal, name: "Cash", kind: .wallet, existing: all)
        }
    }

    @Test func movesLikeTheListReportsIt() {
        // Drag "Bank transfer" (index 2) to the top.
        PaymentMethodList.move(PaymentMethodList.active(all), fromOffsets: [2], toOffset: 0)
        #expect(activeNames == ["Bank transfer", "Cash", "PayPal"])

        // Drag "Bank transfer" (index 0) below "Cash": SwiftUI reports the offset before removal.
        PaymentMethodList.move(PaymentMethodList.active(all), fromOffsets: [0], toOffset: 2)
        #expect(activeNames == ["Cash", "Bank transfer", "PayPal"])
    }

    @Test func archivedMethodsLeaveTheListButKeepTheirPayments() throws {
        let payPal = try #require(all.first { $0.name == "PayPal" })
        let lina = Student(name: "Lina")
        context.insert(lina)
        let payment = try PaymentBook.record(.init(amount: 50, date: .now, method: payPal), for: lina, in: context)

        PaymentMethodList.archive(payPal)

        #expect(!activeNames.contains("PayPal"))
        #expect(PaymentMethodList.archived(all).map(\.name) == ["PayPal"])
        #expect(payment.method === payPal)
        #expect(throws: PaymentMethodList.Problem.inUse) { try PaymentMethodList.delete(payPal, in: context) }
        try context.save()
        #expect(payment.method === payPal)
        #expect(all.count == 3)
    }

    @Test func restoringPutsTheMethodBackAtTheEnd() throws {
        let cash = try #require(all.first { $0.name == "Cash" })
        PaymentMethodList.archive(cash)
        PaymentMethodList.restore(cash, existing: all)
        #expect(activeNames.last == "Cash")
    }

    @Test func unusedMethodsCanBeDeleted() throws {
        let payPal = try #require(all.first { $0.name == "PayPal" })
        try PaymentMethodList.delete(payPal, in: context)
        try context.save()
        #expect(!activeNames.contains("PayPal"))
    }
}

@MainActor
struct ReceivedByMethodTests {
    @Test func groupsByMethodLargestFirstWithUnrecordedTogether() throws {
        let context = ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
        let cash = PaymentMethod(name: "Cash", systemImage: "banknote", kindRaw: "cash", sortOrder: 0)
        let bit = PaymentMethod(name: "Bit", systemImage: "iphone", kindRaw: "wallet", sortOrder: 1, isArchived: true)
        [cash, bit].forEach(context.insert)
        let payments = [(Decimal(100), cash), (50, nil), (200, bit), (30, cash), (25, nil)].map { amount, method in
            let payment = Payment(amount: amount)
            context.insert(payment)
            payment.method = method
            return payment
        }

        let totals = DashboardStats.receivedByMethod(payments, unrecordedName: "Not recorded")

        #expect(totals.map(\.name) == ["Bit", "Cash", "Not recorded"])
        #expect(totals.map(\.amount) == [200, 130, 75])
        #expect(totals.last?.id == nil)

        // Renaming a method keeps its money together under the new name.
        cash.name = "Cash (wallet)"
        #expect(DashboardStats.receivedByMethod(payments, unrecordedName: "Not recorded").map(\.name)
                == ["Bit", "Cash (wallet)", "Not recorded"])
    }

    @Test func noPaymentsMeansNoMethods() {
        #expect(DashboardStats.receivedByMethod([], unrecordedName: "Not recorded").isEmpty)
    }
}
