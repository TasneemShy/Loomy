import Foundation
import Testing
@testable import Loomy

@MainActor
struct SubjectDraftTests {
    private let english = Locale(identifier: "en_IL")

    @Test(arguments: [
        ("82.5", "en_IL", 82.5), ("82,5", "en_IL", 82.5), ("82,5", "de_DE", 82.5), ("1,250.5", "en_US", 1250.5),
        ("٨٢٫٥", "ar_EG", 82.5), (" 90 ", "en_IL", 90), ("82.", "en_IL", 82), ("82.555", "en_IL", 82.56), ("0", "en_IL", 0),
    ])
    func readsPricesInTheUsersLocale(text: String, locale: String, expected: Double) {
        #expect(SubjectDraft.rate(text, locale: Locale(identifier: locale)) == expected)
    }

    @Test func anEmptyPriceIsZero() {
        #expect(SubjectDraft.rate("", locale: english) == 0)
        #expect(SubjectDraft.rate("  ", locale: english) == 0)
    }

    @Test(arguments: ["abc", "12abc", "8.2.5", "-5", "."])
    func textThatIsNotAPriceIsNeverZero(text: String) {
        #expect(SubjectDraft.rate(text, locale: english) == nil)
        let draft = SubjectDraft(name: "Java", onlineGroup: text)
        #expect(!draft.hasValidRates(locale: english))
        #expect(draft.makeSubject(locale: english) == nil)
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func aBlankNameIsNeverSaved(name: String) {
        #expect(SubjectDraft(name: name).makeSubject(locale: english) == nil)

        let subject = Subject(name: "Java")
        SubjectDraft(name: name).apply(to: subject, locale: english)
        #expect(subject.name == "Java")
    }

    @Test func makesASubjectWithEachPriceInItsPlace() throws {
        let draft = SubjectDraft(name: " Java ", isUniversity: false, offlineSolo: "82.5", onlineSolo: "70",
                                 offlineGroup: "60", onlineGroup: "")
        let subject = try #require(draft.makeSubject(locale: english))
        #expect(subject.name == "Java")
        #expect(subject.isUniversity == false)
        #expect(subject.rates == SubjectRates(offlineSolo: 82.5, onlineSolo: 70, offlineGroup: 60, onlineGroup: 0))
    }

    @Test func editingWritesWhatChangedAndKeepsTheOldPriceForUnreadableText() {
        let subject = Subject(name: "Java", offlineSolo: 120, onlineSolo: 100, offlineGroup: 80, onlineGroup: 70)
        var draft = SubjectDraft(subject, locale: english)
        draft.name = "Java 2 "
        draft.isUniversity = false
        draft.offlineSolo = "8.2.5"
        draft.onlineSolo = "105.5"
        draft.offlineGroup = "85"
        draft.onlineGroup = "75"
        draft.apply(to: subject, locale: english)

        #expect(subject.name == "Java 2")
        #expect(subject.isUniversity == false)
        #expect(subject.rates == SubjectRates(offlineSolo: 120, onlineSolo: 105.5, offlineGroup: 85, onlineGroup: 75))
    }

    /// Fields show two decimals; opening and leaving the page must not round what is stored.
    @Test func leavingWithoutEditsChangesNothing() {
        let subject = Subject(name: "Java", offlineSolo: 83.3333)
        SubjectDraft(subject, locale: english).apply(to: subject, locale: english)
        #expect(subject.offlineSoloRate == 83.3333)
    }
}
