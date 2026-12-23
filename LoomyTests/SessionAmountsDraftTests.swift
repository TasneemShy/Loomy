import Foundation
import Testing
@testable import Loomy

struct SessionAmountsDraftTests {
    private let english = Locale(identifier: "en_US")

    @Test func theStandardPriceFollowsTheFormUntilOneIsTyped() {
        let draft = SessionAmountsDraft()
        #expect(draft.priceText(standard: nil, locale: english) == "")
        #expect(draft.priceText(standard: 150, locale: english) == "150")
        #expect(draft.priceText(standard: 187.5, locale: english) == "187.5")
        #expect(draft.price(standard: 187.5, locale: english) == 187.5)
    }

    /// Typed 130 once saved 150, after the hours changed or a student was added.
    @Test func aTypedPriceStaysWhateverElseChanges() {
        var draft = SessionAmountsDraft()
        draft.editPrice("130", standard: 150, locale: english)
        for standard in [150, 300, 110, 130] as [Decimal] {
            #expect(draft.priceText(standard: standard, locale: english) == "130")
            #expect(draft.price(standard: standard, locale: english) == 130)
        }
    }

    @Test func aFieldWritingBackWhatItShowsIsNotTyping() {
        var draft = SessionAmountsDraft()
        draft.editPrice("150", standard: 150, locale: english)
        #expect(draft.typedPrice == nil)
        #expect(draft.price(standard: 300, locale: english) == 300)
    }

    @Test func aPriceTypedBeforeChoosingASubjectStays() {
        var draft = SessionAmountsDraft()
        draft.editPrice("", standard: nil, locale: english)
        #expect(draft.typedPrice == nil)
        draft.editPrice("90", standard: nil, locale: english)
        #expect(draft.price(standard: 150, locale: english) == 90)
    }

    @Test func clearingTheFieldGoesBackToTheStandardPrice() {
        var draft = SessionAmountsDraft()
        draft.editPrice("130", standard: 150, locale: english)
        draft.editPrice("", standard: 150, locale: english)
        #expect(draft.priceText(standard: 150, locale: english) == "")
        #expect(draft.price(standard: 300, locale: english) == 300)
    }

    @Test func zeroIsARealPrice() {
        var draft = SessionAmountsDraft()
        draft.editPrice("0", standard: 150, locale: english)
        #expect(draft.price(standard: 150, locale: english) == 0)
    }

    @Test(arguments: ["abc", "12abc", "-5"])
    func textThatIsNotAnAmountIsRefused(text: String) {
        var draft = SessionAmountsDraft()
        draft.editPrice(text, standard: 150, locale: english)
        draft.editPaid(text, standard: 150, locale: english)
        #expect(draft.price(standard: 150, locale: english) == nil)
        #expect(draft.paidAmount(standard: 150, locale: english) == nil)
    }

    @Test func nothingPaidIsZeroAndChangingThePaidAmountKeepsThePrice() {
        var draft = SessionAmountsDraft()
        #expect(draft.paidAmount(standard: 150, locale: english) == 0)
        draft.editPrice("130", standard: 150, locale: english)
        draft.editPaid("62.5", standard: 150, locale: english)
        #expect(draft.paidAmount(standard: 150, locale: english) == 62.5)
        #expect(draft.price(standard: 300, locale: english) == 130)
    }

    /// Marked as paid before the hours were changed must not leave a small debt behind.
    @Test func paidInFullFollowsThePrice() {
        var draft = SessionAmountsDraft()
        draft.setPaidInFull(true)
        #expect(draft.paidText(standard: 150, locale: english) == "150")
        #expect(draft.paidAmount(standard: 300, locale: english) == 300)
        draft.editPrice("130.5", standard: 300, locale: english)
        #expect(draft.paidText(standard: 300, locale: english) == "130.5")
        #expect(draft.paidAmount(standard: 300, locale: english) == 130.5)
        draft.editPrice("", standard: 300, locale: english)
        #expect(draft.paidText(standard: 300, locale: english) == "300")
        #expect(draft.paidAmount(standard: 300, locale: english) == 300)
    }

    @Test func typingAnAmountEndsPaidInFull() {
        var draft = SessionAmountsDraft()
        draft.setPaidInFull(true)
        draft.editPaid("150", standard: 150, locale: english)
        #expect(draft.isPaidInFull) // the field wrote back what it shows
        draft.editPaid("100", standard: 150, locale: english)
        #expect(!draft.isPaidInFull)
        #expect(draft.paidAmount(standard: 300, locale: english) == 100)
    }

    @Test func turningPaidInFullOffLeavesNothingPaid() {
        var draft = SessionAmountsDraft()
        draft.editPaid("40", standard: 150, locale: english)
        draft.setPaidInFull(true)
        draft.setPaidInFull(false)
        #expect(draft.paidText(standard: 150, locale: english) == "")
        #expect(draft.paidAmount(standard: 150, locale: english) == 0)
    }

    @Test func paidInFullRefusesAPriceThatIsNotAnAmount() {
        var draft = SessionAmountsDraft()
        draft.setPaidInFull(true)
        draft.editPrice("abc", standard: 150, locale: english)
        #expect(draft.paidAmount(standard: 150, locale: english) == nil)
    }
}
