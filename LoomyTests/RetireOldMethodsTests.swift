//
//  RetireOldMethodsTests.swift
//  LoomyTests
//
//  The one-time cleanup of the default payment methods that were dropped (Bit, PayBox).
//

import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct RetireOldMethodsTests {
    let container: ModelContainer
    let context: ModelContext
    let defaults: UserDefaults
    let suiteName = "RetireOldMethodsTests-\(UUID().uuidString)"

    init() throws {
        container = try LoomyStore.makeContainer(inMemory: true, seedDefaults: false)
        context = container.mainContext
        defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
    }

    private var names: [String] {
        let all = (try? context.fetch(FetchDescriptor<PaymentMethod>())) ?? []
        return PaymentMethodList.active(all).map(\.name)
    }

    private var archivedNames: [String] {
        let all = (try? context.fetch(FetchDescriptor<PaymentMethod>())) ?? []
        return PaymentMethodList.archived(all).map(\.name)
    }

    @discardableResult
    private func method(_ name: String, kind: PaymentMethodKind, order: Int) -> PaymentMethod {
        let method = PaymentMethod(name: name, systemImage: kind.systemImage, kindRaw: kind.rawValue, sortOrder: order)
        context.insert(method)
        return method
    }

    /// A store as the old build seeded it.
    private func oldDefaults() -> (bit: PaymentMethod, payBox: PaymentMethod) {
        method("Cash", kind: .cash, order: 0)
        method("Bank transfer", kind: .bank, order: 1)
        let bit = method("Bit", kind: .wallet, order: 2)
        let payBox = method("PayBox", kind: .wallet, order: 3)
        method("PayPal", kind: .wallet, order: 4)
        return (bit, payBox)
    }

    @Test func deletesUnusedOldDefaultsAndArchivesUsedOnes() throws {
        let (_, payBox) = oldDefaults()
        let lina = Student(name: "Lina")
        context.insert(lina)
        let payment = try PaymentBook.record(.init(amount: 45, date: .now, method: payBox), for: lina, in: context)
        try context.save()

        let changed = try PaymentMethodDefaults.retireOldDefaults(in: context, defaults: defaults)

        #expect(changed == 2)
        #expect(names == ["Cash", "Bank transfer", "PayPal"])
        #expect(archivedNames == ["PayBox"])
        #expect(payment.method === payBox)
        #expect(payment.amount == 45)
    }

    /// As at app launch: the store is on disk and opened fresh, so nothing is already loaded in memory.
    @Test func keepsUsedMethodsWhenTheStoreIsReopenedFromDisk() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "retire-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "loomy.store")

        do {
            let first = ModelContext(try LoomyStore.makeContainer(url: url, seedDefaults: false))
            let payBox = PaymentMethod(name: "PayBox", systemImage: "iphone", kindRaw: "wallet", sortOrder: 0)
            first.insert(payBox)
            first.insert(PaymentMethod(name: "Bit", systemImage: "iphone", kindRaw: "wallet", sortOrder: 1))
            let lina = Student(name: "Lina")
            first.insert(lina)
            try PaymentBook.record(.init(amount: 45, date: .now, method: payBox), for: lina, in: first)
            try first.save()
        }

        let reopened = ModelContext(try LoomyStore.makeContainer(url: url, seedDefaults: false))
        #expect(try PaymentMethodDefaults.retireOldDefaults(in: reopened, defaults: defaults) == 2)

        let check = ModelContext(try LoomyStore.makeContainer(url: url, seedDefaults: false))
        let methods = try check.fetch(FetchDescriptor<PaymentMethod>())
        #expect(methods.map(\.name) == ["PayBox"])
        #expect(methods.first?.isArchived == true)
        let payments = try check.fetch(FetchDescriptor<Payment>())
        #expect(payments.count == 1)
        #expect(payments.first?.method?.name == "PayBox")
        #expect(payments.first?.amount == 45)
    }

    @Test func runsOnlyOnceSoAMethodAddedLaterStays() throws {
        _ = oldDefaults()
        try PaymentMethodDefaults.retireOldDefaults(in: context, defaults: defaults)
        #expect(!names.contains("Bit"))

        let all = try context.fetch(FetchDescriptor<PaymentMethod>())
        try PaymentMethodList.add(name: "Bit", kind: .wallet, existing: all, in: context)
        try context.save()

        #expect(try PaymentMethodDefaults.retireOldDefaults(in: context, defaults: defaults) == 0)
        #expect(names.contains("Bit"))
    }

    @Test func leavesOtherMethodsAlone() throws {
        method("Cash", kind: .cash, order: 0)
        method("Bit", kind: .card, order: 1)       // the user changed its type: theirs now
        method("Bit Pro", kind: .wallet, order: 2)
        method("Revolut", kind: .wallet, order: 3)
        try context.save()

        #expect(try PaymentMethodDefaults.retireOldDefaults(in: context, defaults: defaults) == 0)
        #expect(names == ["Cash", "Bit", "Bit Pro", "Revolut"])
    }

    @Test func aFreshStoreIsUntouched() throws {
        try PaymentMethodDefaults.seedIfNeeded(in: context)
        #expect(try PaymentMethodDefaults.retireOldDefaults(in: context, defaults: defaults) == 0)
        #expect(names == ["Cash", "PayPal", "Bank transfer"])
    }
}
