//
//  Payment.swift
//  Loomy
//

import Foundation
import SwiftData

/// The current schema's Payment. Stored properties live in `LoomySchemaV3`.
typealias Payment = LoomySchemaV3.Payment

/// The current schema's PaymentMethod. Stored properties live in `LoomySchemaV3`.
typealias PaymentMethod = LoomySchemaV3.PaymentMethod

extension PaymentMethod {
    var kind: PaymentMethodKind {
        get { PaymentMethodKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}
