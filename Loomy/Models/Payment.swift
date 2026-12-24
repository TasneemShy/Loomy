//
//  Payment.swift
//  Loomy
//

import Foundation
import SwiftData

/// The current schema's Payment. Stored properties live in `LoomySchemaV4`.
typealias Payment = LoomySchemaV4.Payment

/// The current schema's PaymentMethod. Stored properties live in `LoomySchemaV4`.
typealias PaymentMethod = LoomySchemaV4.PaymentMethod

extension PaymentMethod {
    var kind: PaymentMethodKind {
        get { PaymentMethodKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}
