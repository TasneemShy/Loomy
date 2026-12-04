//
//  DataExtensions.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 24/04/2026.
//

import Foundation

extension Array where Element == Student {
    /// Everything students still owe, summed over students who owe (credit does not cancel another's debt).
    var totalGlobalDebt: Decimal {
        reduce(0) { $0 + ($1.balance < 0 ? -$1.balance : 0) }
    }

    /// Money paid in advance, summed over students in credit.
    var totalGlobalExtra: Decimal {
        reduce(0) { $0 + ($1.balance > 0 ? $1.balance : 0) }
    }
}

extension Array where Element == Attendance {
    /// What would have been received if everyone paid everything.
    var totalExpectedEarnings: Decimal {
        reduce(0) { $0 + $1.agreedAmount }
    }
}

extension Array where Element == Payment {
    /// Money actually received.
    var totalReceived: Decimal {
        reduce(0) { $0 + $1.amount }
    }
}
