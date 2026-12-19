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
        draft.paid = text
        #expect(draft.price(standard: 150, locale: english) == nil)
        #expect(draft.paidAmount(locale: english) == nil)
    }

    @Test func nothingPaidIsZeroAndChangingThePaidAmountKeepsThePrice() {
        var draft = SessionAmountsDraft()
        #expect(draft.paidAmount(locale: english) == 0)
        draft.editPrice("130", standard: 150, locale: english)
        draft.paid = "62.5"
        #expect(draft.paidAmount(locale: english) == 62.5)
        #expect(draft.price(standard: 300, locale: english) == 130)
    }
}
