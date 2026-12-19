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

    /// Positive: paid in advance. Negative: still owed.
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
                     subject: attendance.session?.subject?.name ?? Subject.missingName,
                     isOnline: attendance.session?.isOnline ?? false,
                     hours: attendance.session?.hours ?? 0,
                     price: attendance.agreedAmount,
                     paid: allocation.paid(for: attendance.persistentModelID),
                     status: allocation.status(for: attendance.persistentModelID))
            }
            .sorted { $0.date < $1.date }
        payments = student.payments
            .map { PaymentLine(date: $0.date, method: $0.method?.name ?? PaymentMethod.missingName, amount: $0.amount, note: $0.note) }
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
        if balance > 0 { return String(localized: "Paid in advance: \(balance.formatted(currency: currency))") }
        return String(localized: "All paid")
    }
}

// MARK: - PDF

extension Statement {
    /// A4 in points.
    static let pageSize = CGSize(width: 595, height: 842)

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
            renderer.scale = 2 // at 1 the half-point lines between rows round to nothing
            renderer.render { _, draw in
                context.beginPDFPage(nil)
                draw(context)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return data as Data
    }

    /// Fixed heights, in points, of everything on a page, so what fits is known before drawing.
    enum Layout {
        static let margin: CGFloat = 40
        static let gap: CGFloat = 14
        static let header: CGFloat = 84
        static let runningHeader: CGFloat = 14
        static let sectionTitle: CGFloat = 20
        static let row: CGFloat = 18
        static let summary: CGFloat = 54
        static let pageNumber: CGFloat = 12

        /// Room for the tables and the summary.
        static func body(onFirstPage isFirst: Bool) -> CGFloat {
            pageSize.height - 2 * margin - (isFirst ? header : runningHeader) - gap - pageNumber - gap
        }

        /// A table with `rows` rows under its title and column names, and the gap after it.
        /// An empty table says so in one row.
        static func table(rows: Int) -> CGFloat {
            sectionTitle + row * CGFloat(1 + max(rows, 1)) + gap
        }

        static func rowsFitting(in space: CGFloat) -> Int {
            max(Int((space - sectionTitle - row - gap) / row), 0)
        }
    }

    struct Page: Equatable {
        var number: Int
        var count: Int
        /// Which sessions and payments are printed here; nil leaves that table off the page.
        var lines: Range<Int>?
        var payments: Range<Int>?
        /// The totals go on the last page.
        var isLast: Bool { number == count }
    }

    /// All sessions, then all payments, then the totals, on as many pages as they need.
    func pages() -> [Page] {
        /// Rows kept together, so a table doesn't start at the bottom of a page and the totals don't stand alone.
        let together = 3
        var pages: [(lines: Range<Int>?, payments: Range<Int>?)] = [(nil, nil)]
        var space = Layout.body(onFirstPage: true)
        func startPage() {
            pages.append((nil, nil))
            space = Layout.body(onFirstPage: false)
        }

        var next = 0
        repeat {
            if next > 0 { startPage() }
            let end = min(next + Layout.rowsFitting(in: space), lines.count)
            pages[pages.count - 1].lines = next..<end
            space -= Layout.table(rows: end - next)
            next = end
        } while next < lines.count

        next = 0
        let smallest = Layout.table(rows: min(payments.count, together)) + (payments.count <= together ? Layout.summary : 0)
        if space < smallest { startPage() }
        repeat {
            if next > 0 { startPage() }
            var end = min(next + Layout.rowsFitting(in: space), payments.count)
            if end == payments.count, end - next > together, space < Layout.table(rows: end - next) + Layout.summary {
                end -= together
            }
            pages[pages.count - 1].payments = next..<end
            space -= Layout.table(rows: end - next)
            next = end
        } while next < payments.count

        return pages.enumerated().map {
            Page(number: $0.offset + 1, count: pages.count, lines: $0.element.lines, payments: $0.element.payments)
        }
    }
}

/// One printed page. Plain black on white so it prints and faxes well, whatever the app theme.
private struct StatementPageView: View {
    private typealias Layout = Statement.Layout

    let statement: Statement
    let page: Statement.Page

    var body: some View {
        VStack(alignment: .leading, spacing: Layout.gap) {
            if page.number == 1 { header } else { runningHeader }
            if let lines = page.lines { sessionsTable(lines) }
            if let payments = page.payments { paymentsTable(payments) }
            if page.isLast { summary }
            Spacer(minLength: 0)
            Text("Page \(page.number) of \(page.count)")
                .font(.system(size: 8))
                .foregroundStyle(.gray)
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: Layout.pageNumber)
        }
        .padding(Layout.margin)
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
            Text("Created \(statement.createdAt.formatted(.gregorian(date: .long, time: .omitted)))")
                .font(.system(size: 10)).foregroundStyle(.gray)
        }
        .lineLimit(1)
        .frame(height: Layout.header, alignment: .top)
    }

    /// Says whose statement a later page belongs to.
    private var runningHeader: some View {
        Text("Statement – \(statement.studentName)")
            .font(.system(size: 10, weight: .semibold))
            .lineLimit(1)
            .frame(height: Layout.runningHeader)
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .frame(height: Layout.sectionTitle, alignment: .top)
    }

    private func emptyRow(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.system(size: 10)).frame(height: Layout.row)
    }

    private func sessionsTable(_ lines: Range<Int>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(lines.lowerBound == 0 ? "Sessions" : "Sessions (continued)")
            if statement.lines.isEmpty {
                emptyRow("No sessions yet.")
            } else {
                row(["Date", "Subject", "Type", "Hours", "Price", "Paid", "Status"], bold: true)
                ForEach(lines, id: \.self) { index in
                    let line = statement.lines[index]
                    row([line.date.formatted(.gregorian(date: .abbreviated, time: .omitted)), line.subject,
                         line.isOnline ? String(localized: "Online") : String(localized: "In person"),
                         line.hours.formatted(.number.precision(.fractionLength(0...2))),
                         line.price.formatted(currency: statement.currency), line.paid.formatted(currency: statement.currency),
                         CSVExport.statusText(line.status)])
                }
            }
        }
    }

    private func paymentsTable(_ payments: Range<Int>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(payments.lowerBound == 0 ? "Payments" : "Payments (continued)")
            if statement.payments.isEmpty {
                emptyRow("No payments yet.")
            } else {
                row(["Date", "Method", "Amount", "Note"], bold: true, widths: [1.2, 1.2, 1, 2.6])
                ForEach(payments, id: \.self) { index in
                    let payment = statement.payments[index]
                    row([payment.date.formatted(.gregorian(date: .abbreviated, time: .omitted)), payment.method,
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
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .frame(height: Layout.summary, alignment: .top)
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
        .frame(height: Layout.row)
        .overlay(alignment: .bottom) { Rectangle().fill(.gray.opacity(bold ? 0.6 : 0.2)).frame(height: 0.5) }
    }

    /// The page width inside the margins, shared out by weight.
    private func columnWidth(_ index: Int, of widths: [CGFloat]) -> CGFloat {
        let usable = Statement.pageSize.width - 2 * Layout.margin - 6 * CGFloat(widths.count - 1)
        return usable * widths[index] / widths.reduce(0, +)
    }
}
