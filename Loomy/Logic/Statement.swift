//
//  Statement.swift
//  Loomy
//
//  A student's statement as a PDF to send to a parent (R3.2, design D5): what was taught,
//  what it cost, what was paid, and the balance.
//

import Foundation
import SwiftData
import SwiftUI

/// The numbers on a statement, worked out from one student. Kept apart from drawing so it can be tested.
nonisolated struct Statement: Equatable {
    struct Line: Equatable {
        var date: Date
        var subject: String
        var isOnline: Bool
        var hours: Double
        var price: Decimal
        var paid: Decimal
        var status: PaymentStatus
    }

    struct PaymentLine: Equatable {
        var date: Date
        var method: String
        var amount: Decimal
        var note: String
    }

    var studentName: String
    var parentName: String?
    var createdAt: Date
    var currency: Currency
    var lines: [Line]
    var payments: [PaymentLine]
    var totalOwed: Decimal
    var totalPaid: Decimal

    /// Positive: in credit. Negative: still owed.
    var balance: Decimal { totalPaid - totalOwed }

    @MainActor
    init(student: Student, currency: Currency, now: Date = .now) {
        let allocation = student.allocation
        studentName = student.name
        parentName = student.parentName.flatMap { $0.isEmpty ? nil : $0 }
        createdAt = now
        self.currency = currency
        lines = student.attendanceRecords
            .map { attendance in
                Line(date: attendance.session?.date ?? .distantPast,
                     subject: attendance.session?.subject?.name ?? String(localized: "No subject"),
                     isOnline: attendance.session?.isOnline ?? false,
                     hours: attendance.session?.hours ?? 0,
                     price: attendance.agreedAmount,
                     paid: allocation.paid(for: attendance.persistentModelID),
                     status: allocation.status(for: attendance.persistentModelID))
            }
            .sorted { $0.date < $1.date }
        payments = student.payments
            .map { PaymentLine(date: $0.date, method: $0.method?.name ?? String(localized: "Not recorded"), amount: $0.amount, note: $0.note) }
            .sorted { $0.date < $1.date }
        totalOwed = student.totalAgreed
        totalPaid = student.totalPaid
    }

    /// "Statement – Lina 2026-12-10"
    var fileName: String {
        let safeName = studentName.components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>")).joined(separator: " ")
        return String(localized: "Statement – \(safeName) \(CSV.day(createdAt))")
    }

    /// The balance in words, as it reads at the bottom of the statement.
    @MainActor var balanceText: String {
        if balance < 0 { return String(localized: "Still to pay: \((-balance).formatted(currency: currency))") }
        if balance > 0 { return String(localized: "In credit: \(balance.formatted(currency: currency))") }
        return String(localized: "All paid")
    }
}

// MARK: - PDF

extension Statement {
    /// A4 in points.
    static let pageSize = CGSize(width: 595, height: 842)
    static let sessionRowsPerPage = 24

    /// Draws the statement on as many A4 pages as it needs.
    @MainActor
    func pdf() -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: Self.pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }

        for page in pages() {
            let renderer = ImageRenderer(content: StatementPageView(statement: self, page: page)
                .frame(width: Self.pageSize.width, height: Self.pageSize.height)
                .environment(\.colorScheme, .light)
                .environment(\.dynamicTypeSize, .large))
            renderer.proposedSize = ProposedViewSize(Self.pageSize)
            renderer.render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return data as Data
    }

    struct Page: Equatable {
        var number: Int
        var count: Int
        var lines: Range<Int>
        /// The summary and payments go on the last page.
        var isLast: Bool { number == count }
    }

    /// Session lines split over pages; the last page keeps room for the payments and totals.
    func pages() -> [Page] {
        let perPage = Self.sessionRowsPerPage
        let lastPageRows = max(perPage - 6 - payments.count, 4)
        var ranges: [Range<Int>] = []
        var start = 0
        while lines.count - start > lastPageRows {
            let end = min(start + perPage, lines.count)
            ranges.append(start..<end)
            start = end
        }
        ranges.append(start..<lines.count)
        return ranges.enumerated().map { Page(number: $0.offset + 1, count: ranges.count, lines: $0.element) }
    }
}

/// One printed page. Plain black on white so it prints and faxes well, whatever the app theme.
private struct StatementPageView: View {
    let statement: Statement
    let page: Statement.Page

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if page.number == 1 { header }
            sessionsTable
            if page.isLast {
                paymentsTable
                summary
            }
            Spacer(minLength: 0)
            Text("Page \(page.number) of \(page.count)")
                .font(.system(size: 8))
                .foregroundStyle(.gray)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(40)
        .foregroundStyle(.black)
        .background(.white)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Statement").font(.system(size: 22, weight: .bold))
            Text(statement.studentName).font(.system(size: 14, weight: .semibold))
            if let parent = statement.parentName {
                Text("Parent: \(parent)").font(.system(size: 10))
            }
            Text("Created \(statement.createdAt.formatted(date: .long, time: .omitted))")
                .font(.system(size: 10)).foregroundStyle(.gray)
        }
    }

    private var sessionsTable: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(page.number == 1 ? "Sessions" : "Sessions (continued)").font(.system(size: 12, weight: .semibold)).padding(.bottom, 4)
            if statement.lines.isEmpty {
                Text("No sessions yet.").font(.system(size: 10))
            } else {
                row(["Date", "Subject", "Type", "Hours", "Price", "Paid", "Status"], bold: true)
                ForEach(page.lines, id: \.self) { index in
                    let line = statement.lines[index]
                    row([line.date.formatted(date: .abbreviated, time: .omitted), line.subject,
                         line.isOnline ? String(localized: "Online") : String(localized: "In person"),
                         line.hours.formatted(.number.precision(.fractionLength(0...2))),
                         line.price.formatted(currency: statement.currency), line.paid.formatted(currency: statement.currency),
                         CSVExport.statusText(line.status)])
                }
            }
        }
    }

    private var paymentsTable: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Payments").font(.system(size: 12, weight: .semibold)).padding(.bottom, 4)
            if statement.payments.isEmpty {
                Text("No payments yet.").font(.system(size: 10))
            } else {
                row(["Date", "Method", "Amount", "Note"], bold: true, widths: [1.2, 1.2, 1, 2.6])
                ForEach(statement.payments.indices, id: \.self) { index in
                    let payment = statement.payments[index]
                    row([payment.date.formatted(date: .abbreviated, time: .omitted), payment.method,
                         payment.amount.formatted(currency: statement.currency), payment.note],
                        widths: [1.2, 1.2, 1, 2.6])
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text("Total for sessions: \(statement.totalOwed.formatted(currency: statement.currency))")
            Text("Total paid: \(statement.totalPaid.formatted(currency: statement.currency))")
            Text(statement.balanceText).font(.system(size: 13, weight: .bold))
        }
        .font(.system(size: 11))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func row(_ cells: [String], bold: Bool = false, widths: [CGFloat] = [1.3, 1.6, 1, 0.7, 1, 1, 1.1]) -> some View {
        HStack(spacing: 6) {
            ForEach(cells.indices, id: \.self) { index in
                Text(cells[index])
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: columnWidth(index, of: widths), alignment: .leading)
            }
        }
        .font(.system(size: 9, weight: bold ? .semibold : .regular))
        .padding(.vertical, 3)
        .overlay(alignment: .bottom) { Rectangle().fill(.gray.opacity(bold ? 0.6 : 0.2)).frame(height: 0.5) }
    }

    /// The page width inside the margins, shared out by weight.
    private func columnWidth(_ index: Int, of widths: [CGFloat]) -> CGFloat {
        let usable = Statement.pageSize.width - 80 - 6 * CGFloat(widths.count - 1)
        return usable * widths[index] / widths.reduce(0, +)
    }
}
