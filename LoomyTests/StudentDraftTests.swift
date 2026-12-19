import Foundation
import SwiftData
import Testing
@testable import Loomy

@MainActor
struct StudentDraftTests {
    private func draft(_ name: String) -> StudentDraft {
        var draft = StudentDraft()
        draft.name = name
        return draft
    }

    @Test func aStudentNeedsANameAndEmptyFieldsAreNotStored() throws {
        #expect(draft("  ").makeStudent() == nil)
        var typed = draft(" Lina Sample ")
        typed.phone = "  "
        typed.parentName = " Rana "
        typed.notes = "Exam in May\n"
        let student = try #require(typed.makeStudent())
        #expect(student.name == "Lina Sample")
        #expect(student.phoneNumber == nil)
        #expect(student.parentName == "Rana")
        #expect(student.parentPhoneNumber == nil)
        #expect(student.notes == "Exam in May")
    }

    @Test func editingChangesTheDetailsAndLeavesTheNotes() {
        let student = Student(name: "Lina", notes: "Old", phoneNumber: "050", parentName: "Rana", parentPhoneNumber: "051")
        var edited = StudentDraft(student)
        #expect(edited.hasParent)
        student.notes = "Typed on the page meanwhile"
        edited.name = "Lina Sample"
        edited.phone = "052"
        edited.parentName = ""
        edited.parentPhone = ""
        edited.applyDetails(to: student)
        #expect(student.name == "Lina Sample")
        #expect(student.phoneNumber == "052")
        #expect(student.parentName == nil)
        #expect(student.parentPhoneNumber == nil)
        #expect(student.notes == "Typed on the page meanwhile")
    }

    @Test func phonesAreWrittenWithOrdinaryDigits() {
        var typed = draft("Lina")
        typed.phone = "٠٥٠-١٢٣"
        typed.parentPhone = "+٩٧٢ 50"
        #expect(typed.phone == "050-123")
        #expect(typed.parentPhone == "+972 50")
        // One saved before this rule.
        let saved = StudentDraft(Student(name: "Lina", phoneNumber: "٠٥٠", parentPhoneNumber: "٠٥١"))
        #expect(saved.phone == "050")
        #expect(saved.parentPhone == "051")
    }

    @Test func anEmptiedNameChangesNothing() {
        let student = Student(name: "Lina", phoneNumber: "050")
        var edited = StudentDraft(student)
        edited.name = " "
        edited.phone = "052"
        edited.applyDetails(to: student)
        #expect(student.name == "Lina")
        #expect(student.phoneNumber == "050")
    }

    @Test(arguments: ["Lina Sample", "lina sample", "  Lina   Sample ", "Lína Sample"])
    func theSameNameIsNoticed(typed: String) {
        let lina = Student(name: "Lina Sample")
        #expect(draft(typed).sameName(in: [Student(name: "Omar"), lina]) === lina)
    }

    @Test func otherNamesAndNoNameAreNotDuplicates() {
        let students = [Student(name: "Lina Sample"), Student(name: " ")]
        #expect(draft("Lina").sameName(in: students) == nil)
        #expect(draft("").sameName(in: students) == nil)
    }

    @Test func editingAsksOnlyWhenTheNameBecomesSomeoneElses() {
        let lina = Student(name: "Lina Sample"), twin = Student(name: "Lina Sample"), omar = Student(name: "Omar")
        let all = [lina, twin, omar]
        // Two students already share the name on purpose; changing a phone must not ask again.
        #expect(draft("Lina Sample").sameName(in: all, editing: lina) == nil)
        #expect(draft("omar").sameName(in: all, editing: lina) === omar)
    }
}

struct ContactLinkTests {
    @Test func callsAndMessagesUseOnlyTheDigits() {
        #expect(ContactLink.call("050-123 4567")?.absoluteString == "tel:0501234567")
        #expect(ContactLink.message(" +972 (50) 123-4567")?.absoluteString == "sms:+972501234567")
        #expect(ContactLink.call("٠٥٠١٢٣")?.absoluteString == "tel:050123")
        #expect(ContactLink.call("+44 (0)20 7946 0000")?.absoluteString == "tel:+442079460000")
        // Contacts often wraps numbers in invisible direction marks.
        #expect(ContactLink.call("\u{202A}+972 50-123-4567\u{202C}")?.absoluteString == "tel:+972501234567")
        #expect(ContactLink.call("ask her mother") == nil)
        #expect(ContactLink.message("") == nil)
    }

    @Test(arguments: [
        ("+972 50-123-4567", "US", "972501234567"), ("00970 59 123 4567", "IL", "970591234567"),
        ("050-123-4567", "IL", "972501234567"), ("٠٥٠١٢٣٤٥٦٧", "IL", "972501234567"),
        ("07911 123456", "GB", "447911123456"), ("(415) 555-0100", "US", "14155550100"), ("1 415 555 0100", "CA", "14155550100"),
    ])
    func whatsAppGetsTheInternationalNumber(phone: String, region: String, expected: String) {
        #expect(ContactLink.whatsApp(phone, region: region)?.absoluteString == "whatsapp://send?phone=\(expected)")
    }

    @Test func whatsAppIsNotOfferedWhenTheCountryIsUnknown() {
        #expect(ContactLink.whatsApp("050-123-4567", region: nil) == nil)
        #expect(ContactLink.whatsApp("050-123-4567", region: "JP") == nil)
        #expect(ContactLink.whatsApp("123-4567", region: "IL") == nil)
        #expect(ContactLink.whatsApp("555-0100", region: "US") == nil)
    }
}
