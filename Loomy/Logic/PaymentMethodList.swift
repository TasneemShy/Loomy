//
//  PaymentMethodList.swift
//  Loomy
//
//  The user's list of payment methods: add, rename, reorder, archive (R2.2).
//  Methods in use are archived, never deleted, so old payments keep showing how they were paid.
//

import Foundation
import SwiftData

enum PaymentMethodList {
    enum Problem: Error, Equatable {
        case emptyName
        /// Another method, active or archived, already has this name.
        case duplicateName
        case inUse
    }

    /// Methods to offer for new payments, in the user's order.
    static func active(_ methods: [PaymentMethod]) -> [PaymentMethod] {
        methods.filter { !$0.isArchived }.sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }
    }

    static func archived(_ methods: [PaymentMethod]) -> [PaymentMethod] {
        methods.filter(\.isArchived).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Adds a method at the end of the list.
    @discardableResult
    static func add(name: String, kind: PaymentMethodKind, existing: [PaymentMethod], in context: ModelContext) throws -> PaymentMethod {
        let name = try checkedName(name, existing: existing, excluding: nil)
        let method = PaymentMethod(name: name, systemImage: kind.systemImage, kindRaw: kind.rawValue,
                                   sortOrder: nextSortOrder(existing))
        context.insert(method)
        return method
    }

    /// Changes the name and kind; the icon follows the kind.
    static func edit(_ method: PaymentMethod, name: String, kind: PaymentMethodKind, existing: [PaymentMethod]) throws {
        method.name = try checkedName(name, existing: existing, excluding: method)
        if method.kind != kind {
            method.kind = kind
            method.systemImage = kind.systemImage
        }
    }

    /// Reorders the active list the way `List.onMove` reports it, then numbers it 0, 1, 2…
    static func move(_ active: [PaymentMethod], fromOffsets source: IndexSet, toOffset destination: Int) {
        var ordered = active
        let moving = source.map { ordered[$0] }
        for index in source.sorted(by: >) { ordered.remove(at: index) }
        let insertAt = destination - source.filter { $0 < destination }.count
        ordered.insert(contentsOf: moving, at: insertAt)
        for (index, method) in ordered.enumerated() { method.sortOrder = index }
    }

    static func archive(_ method: PaymentMethod) {
        method.isArchived = true
    }

    /// Brings an archived method back at the end of the active list.
    static func restore(_ method: PaymentMethod, existing: [PaymentMethod]) {
        method.sortOrder = nextSortOrder(existing.filter { $0 !== method })
        method.isArchived = false
    }

    /// Only a method no payment uses can be deleted; others are archived.
    static func delete(_ method: PaymentMethod, in context: ModelContext) throws {
        guard method.payments.isEmpty else { throw Problem.inUse }
        context.delete(method)
    }

    private static func nextSortOrder(_ methods: [PaymentMethod]) -> Int {
        (methods.filter { !$0.isArchived }.map(\.sortOrder).max() ?? -1) + 1
    }

    private static func checkedName(_ name: String, existing: [PaymentMethod], excluding method: PaymentMethod?) throws -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw Problem.emptyName }
        let taken = existing.contains { other in
            other !== method && other.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
        guard !taken else { throw Problem.duplicateName }
        return name
    }
}

extension PaymentMethodKind {
    /// The icon a method of this kind shows.
    var systemImage: String {
        switch self {
        case .cash: "banknote"
        case .bank: "building.columns"
        case .wallet: "iphone"
        case .card: "creditcard"
        case .other: "ellipsis.circle"
        }
    }
}
