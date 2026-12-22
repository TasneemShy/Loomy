//
//  ReadableWidthTests.swift
//  LoomyTests
//

import CoreGraphics
import Testing
@testable import Loomy

/// R5.4: content keeps a comfortable width on iPad, and iPhone screens stay as they are.
struct ReadableWidthTests {
    @Test func narrowScreensGetNoExtraMargin() {
        #expect(ReadableWidth.margin(forWidth: 375, maxWidth: 720) == 0)
        #expect(ReadableWidth.margin(forWidth: 440, maxWidth: 720) == 0)
        #expect(ReadableWidth.margin(forWidth: 720, maxWidth: 720) == 0)
    }

    @Test func wideScreensAreCentredAtTheMaximumWidth() {
        let width: CGFloat = 1032
        let margin = ReadableWidth.margin(forWidth: width, maxWidth: 720)
        #expect(margin == 156)
        #expect(width - 2 * margin == 720)
    }

    @Test func oddExtraSpaceNeverMakesTheColumnNarrower() {
        let margin = ReadableWidth.margin(forWidth: 1001, maxWidth: 720)
        #expect(margin == 140)
        #expect(1001 - 2 * margin >= 720)
    }

    @Test func unmeasuredWidthGetsNoMargin() {
        #expect(ReadableWidth.margin(forWidth: 0, maxWidth: 720) == 0)
        #expect(ReadableWidth.margin(forWidth: .infinity, maxWidth: 720) == 0)
    }
}
