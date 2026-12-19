//
//  StatementPagesTests.swift
//  LoomyTests
//
//  The statement PDF with any number of sessions and payments (QA check EXP-07).
//

import Foundation
import PDFKit
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct StatementPagesTests {
    /// Every session costs 1000 + its number and every payment is 5000 + its number, so each row can be found in the PDF.
    private func statement(sessions: Int, payments: Int) throws -> Statement {
        let context = ModelContext(try LoomyStore.makeContainer(inMemory: true, seedDefaults: false))
        let lina = Student(name: "Lina Sample", parentName: "Rana Sample")
        context.insert(lina)
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        for number in 0..<sessions {
            let session = Session(date: start.addingTimeInterval(86_400 * Double(number)))
            context.insert(session)
            context.insert(Attendance(student: lina, session: session, agreedAmount: Decimal(1000 + number)))
        }
        for number in 0..<payments {
            let payment = Payment(amount: Decimal(5000 + number), date: start.addingTimeInterval(86_400 * Double(number)))
            context.insert(payment)
            payment.student = lina
        }
        return Statement(student: lina, currency: .ils)
    }

    @Test(arguments: [(0, 0), (4, 45), (4, 38), (4, 150), (60, 45), (28, 2), (29, 0), (33, 1)])
    func everythingIsPrintedInsideThePages(sessions: Int, payments: Int) throws {
        let statement = try statement(sessions: sessions, payments: payments)
        let document = try #require(PDFDocument(data: statement.pdf()))
        let pages = (0..<document.pageCount).compactMap(document.page)
        let texts = pages.map { $0.string ?? "" }
        let all = texts.joined(separator: "\n")

        for number in 0..<sessions { #expect(all.contains(Decimal(1000 + number).formatted(currency: .ils))) }
        for number in 0..<payments { #expect(all.contains(Decimal(5000 + number).formatted(currency: .ils))) }
        #expect(texts.first?.contains("Parent: Rana Sample") == true)
        #expect(texts.last?.contains("Total paid: \(statement.totalPaid.formatted(currency: .ils))") == true)
        #expect(texts.last?.contains(statement.balanceText) == true)

        for (index, page) in pages.enumerated() {
            #expect(texts[index].contains("Lina Sample"))
            #expect(texts[index].contains("Page \(index + 1) of \(pages.count)"))
            let printed = try #require(page.selection(for: page.bounds(for: .mediaBox))).bounds(for: page)
            #expect(printed.minY >= 30 && printed.maxY <= Statement.pageSize.height - 30, "cut on page \(index + 1): \(printed)")
        }
    }

    /// Every mix of up to 80 sessions and 80 payments: nothing lost or printed twice, nothing over the edge,
    /// no empty "(continued)" table, and the totals never alone on a page.
    @Test func everyMixFitsItsPages() throws {
        typealias Layout = Statement.Layout
        var statement = try statement(sessions: 1, payments: 1)
        let line = statement.lines[0], payment = statement.payments[0]
        for sessions in 0...80 {
            for payments in 0...80 {
                statement.lines = Array(repeating: line, count: sessions)
                statement.payments = Array(repeating: payment, count: payments)
                let pages = statement.pages()
                let name: Comment = "\(sessions) sessions, \(payments) payments"
                #expect(pages.flatMap { Array($0.lines ?? 0..<0) } == Array(0..<sessions), name)
                #expect(pages.flatMap { Array($0.payments ?? 0..<0) } == Array(0..<payments), name)
                #expect(pages.last?.payments != nil, name)
                for page in pages {
                    let used = [page.lines, page.payments].compactMap { $0.map { Layout.table(rows: $0.count) } }.reduce(0, +)
                        + (page.isLast ? Layout.summary : 0)
                    #expect(used <= Layout.body(onFirstPage: page.number == 1), name)
                    #expect(page.lines?.isEmpty != true || sessions == 0, name)
                    #expect(page.payments?.isEmpty != true || payments == 0, name)
                }
            }
        }
    }

    /// Half-point lines round to nothing when the page is laid out on whole points.
    @Test func everyRowHasItsLine() throws {
        let document = try #require(PDFDocument(data: try statement(sessions: 3, payments: 2).pdf()))
        let page = try #require(document.page(at: 0))
        let scale = 4, height = Int(Statement.pageSize.height) * scale
        // A strip near the right margin, where the payment rows have no text: only lines cross it.
        var pixels = [UInt8](repeating: 255, count: height)
        let context = try #require(CGContext(data: &pixels, width: 1, height: height, bitsPerComponent: 8, bytesPerRow: 1,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        context.translateBy(x: -(Statement.pageSize.width - Statement.Layout.margin - 1), y: 0)
        page.draw(with: .mediaBox, to: context)
        let lines = pixels.indices.dropFirst().filter { pixels[$0] < 250 && pixels[$0 - 1] >= 250 }.count
        // Two tables: column names plus rows. The totals below them are text and may add a few more.
        #expect(lines >= 4 + 3)
    }
}
