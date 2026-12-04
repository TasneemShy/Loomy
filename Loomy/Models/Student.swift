//
//  Student.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 23/04/2026.
//

import Foundation
import SwiftData

/// The current schema's Student. Stored properties live in `LoomySchemaV2`.
typealias Student = LoomySchemaV2.Student

extension Student {
    // MARK: - Financial Computed Properties
    /// إجمالي المبلغ المتفق عليه (مجموع كل الحصص)
    var totalAgreed: Double {
        attendanceRecords.reduce(0) { $0 + $1.agreedRate }
    }
    
    /// إجمالي المبلغ المدفوع فعلياً
    var totalPaid: Double {
        attendanceRecords.reduce(0) { $0 + $1.amountPaid }
    }
    
    /// إجمالي الرصيد (موجب يعني إكسترا، سالب يعني نيد)
    var totalBalance: Double {
        attendanceRecords.reduce(0) { $0 + $1.balance }
    }
    
    /// نسخة ثانية من الرصيد (للتوافق مع الأكواد القديمة)
    var balance: Double {
        totalPaid - totalAgreed
    }
    
    // MARK: - Time Computed Properties
    /// الساعات الأونلاين
    var onlineHours: Double {
        attendanceRecords.filter { $0.session?.isOnline == true }
            .reduce(0) { $0 + ($1.session?.hours ?? 0) }
    }

    /// الساعات الوجاهية (Offline)
    var offlineHours: Double {
        attendanceRecords.filter { $0.session?.isOnline == false }
            .reduce(0) { $0 + ($1.session?.hours ?? 0) }
    }

    /// إجمالي الساعات (أونلاين + أوفلاين)
    var totalHours: Double {
        onlineHours + offlineHours
    }
}
