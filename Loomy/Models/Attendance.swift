//
//  Attendance.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import Foundation
import SwiftData

/// The current schema's Attendance. Stored properties live in `LoomySchemaV2`.
typealias Attendance = LoomySchemaV2.Attendance

extension Attendance {
    // MARK: - Computed Properties
    /// الحسبة الصحيحة للرصيد في هذه الحصة
    /// (سالب) يعني الطالب مديون | (موجب) يعني دافع زيادة
    var balance: Double {
        amountPaid - agreedRate
    }
    
    /// لمعرفة إذا الحصة مدفوعة بالكامل أم لا
    var isFullyPaid: Bool {
        amountPaid >= agreedRate
    }
}
