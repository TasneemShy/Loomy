//
//  CSVExport.swift
//  Loomy
//
//  Students, sessions and payments as spreadsheets (R3.2, design D5).
//  Amounts are plain numbers with a "." ("62.5") so any spreadsheet can add them up;
//  the currency is in the column title. Dates are yyyy-MM-dd.
//

import Foundation
import SwiftData

nonisolated enum CSV {
    /// One line of cells. Text that a spreadsheet would run as a formula (=, +, -, @) is
    /// prefixed with ' so a student's name can never become a formula.
    static func row(_ cells: [Cell]) -> String {
        cells.map(\.escaped).joined(separator: ",")
    }

    /// A whole file: a byte-order mark so Excel reads Arabic and other non-Latin names correctly,
    /// then lines separated by CRLF as RFC 4180 asks.
    static func file(header: [String], rows: [[Cell]]) -> Data {
        let lines = [row(header.map(Cell.text))] + rows.map(row)
        return Data("\u{FEFF}".utf8) + Data((lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    /// "2026-12-10" in the user's time zone (ISO-8601 formatting would use UTC and can show the day before).
    static func day(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    enum Cell: Equatable {
        case text(String)
        case number(Decimal)
        case hours(Double)
        case date(Date)

        var escaped: String {
            switch self {
            case .number(let value):
                return NSDecimalNumber(decimal: Money.rounded(value)).description(withLocale: Locale(identifier: "en_US_POSIX"))
            case .hours(let value):
                return value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
            case .date(let value):
                return CSV.day(value)
            case .text(var value):
                if let first = value.first, "=+-@\t\r".contains(first) { value = "'" + value }
                guard value.contains(where: { ",\"\n\r".contains($0) }) else { return value }
                return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
        }
    }
}

/// The three spreadsheets, built from what is in the store.
nonisolated struct CSVExport {
    var students: Data
    var sessions: Data
    var payments: Data

    @MainActor
    init(context: ModelContext, currency: Currency) throws {
        let code = currency.name
        let students = try context.fetch(FetchDescriptor<Student>(sortBy: [SortDescriptor(\.name)]))
        let payments = try context.fetch(FetchDescriptor<Payment>(sortBy: [SortDescriptor(\.date)]))

        self.students = CSV.file(
            header: ["Name", "Phone", "Parent", "Parent phone", "Sessions", "Hours",
                     "Owed (\(code))", "Paid (\(code))", "Balance (\(code))", "Notes"],
            rows: students.map { student in
                [.text(student.name), .text(student.phoneNumber ?? ""), .text(student.parentName ?? ""),
                 .text(student.parentPhoneNumber ?? ""), .number(Decimal(student.attendanceRecords.count)),
                 .hours(student.totalHours), .number(student.totalAgreed), .number(student.totalPaid),
                 .number(student.balance), .text(student.notes)]
            }
        )

        // One row per student per session, with what that student owes and how much of it is covered.
        var sessionRows: [(date: Date, name: String, cells: [CSV.Cell])] = []
        for student in students {
            let allocation = student.allocation
            for attendance in student.attendanceRecords {
                let date = attendance.session?.date ?? .distantPast
                let paid = allocation.paid(for: attendance.persistentModelID)
                sessionRows.append((date, student.name, [
                    .date(date), .text(attendance.session?.subject?.name ?? String(localized: "No subject")),
                    .text(student.name), .text(attendance.session?.isOnline == true ? String(localized: "Online") : String(localized: "In person")),
                    .hours(attendance.session?.hours ?? 0), .number(attendance.agreedAmount), .number(paid),
                    .text(Self.statusText(allocation.status(for: attendance.persistentModelID))),
                ]))
            }
        }
        sessionRows.sort { $0.date != $1.date ? $0.date < $1.date : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        self.sessions = CSV.file(
            header: ["Date", "Subject", "Student", "Type", "Hours", "Price (\(code))", "Paid (\(code))", "Status"],
            rows: sessionRows.map(\.cells)
        )

        self.payments = CSV.file(
            header: ["Date", "Student", "Amount (\(code))", "Method", "For sessions", "Note"],
            rows: payments.map { payment in
                [.date(payment.date), .text(payment.student?.name ?? ""), .number(payment.amount),
                 .text(payment.method?.name ?? String(localized: "Not recorded")),
                 .text(payment.attendances.compactMap { $0.session?.date }.sorted()
                    .map { CSV.Cell.date($0).escaped }.joined(separator: " ")),
                 .text(payment.note)]
            }
        )
    }

    static func statusText(_ status: PaymentStatus) -> String {
        switch status {
        case .paid: String(localized: "Paid")
        case .partial: String(localized: "Partly paid")
        case .unpaid: String(localized: "Unpaid")
        }
    }
}
