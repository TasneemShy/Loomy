//
//  StudentDraft.swift
//  Loomy
//
//  What is typed in New Student and Edit Student, kept apart from the student until it is saved.
//

import Foundation

struct StudentDraft: Equatable {
    var name = ""
    var phone = "" { didSet { phone = ContactLink.display(phone) } }
    var parentName = ""
    var parentPhone = "" { didSet { parentPhone = ContactLink.display(parentPhone) } }
    var notes = ""
    var usualSubject: Subject?
    /// As typed; empty means the subject's price.
    var pricePerHour = ""

    init() {}

    init(_ student: Student, locale: Locale = .current) {
        name = student.name
        phone = ContactLink.display(student.phoneNumber ?? "")
        parentName = student.parentName ?? ""
        parentPhone = ContactLink.display(student.parentPhoneNumber ?? "")
        notes = student.notes
        usualSubject = student.usualSubject
        pricePerHour = student.pricePerHour.map { Money.editingText($0, locale: locale) } ?? ""
    }

    /// The name to save, or nil while there is none.
    var validName: String? { Self.filled(name) }

    var hasParent: Bool { Self.filled(parentName) != nil || Self.filled(parentPhone) != nil }

    func hasValidPrice(locale: Locale = .current) -> Bool {
        Self.filled(pricePerHour) == nil || price(locale: locale) != nil
    }

    private func price(locale: Locale) -> Decimal? {
        guard let text = Self.filled(pricePerHour), let price = Money.parse(text, locale: locale), price >= 0 else { return nil }
        return Money.rounded(price)
    }

    /// A new student, or nil while the name is empty or the price can't be read.
    func makeStudent(locale: Locale = .current) -> Student? {
        guard let validName, hasValidPrice(locale: locale) else { return nil }
        let student = Student(
            name: validName,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            phoneNumber: Self.filled(phone),
            parentName: Self.filled(parentName),
            parentPhoneNumber: Self.filled(parentPhone),
            pricePerHour: price(locale: locale)
        )
        student.usualSubject = usualSubject
        return student
    }

    /// Saves everything but the notes, which are edited on the student's own page.
    func applyDetails(to student: Student, locale: Locale = .current) {
        guard let validName, hasValidPrice(locale: locale) else { return }
        student.name = validName
        student.phoneNumber = Self.filled(phone)
        student.parentName = Self.filled(parentName)
        student.parentPhoneNumber = Self.filled(parentPhone)
        student.usualSubject = usualSubject
        student.pricePerHour = price(locale: locale)
    }

    /// The student who already has this name, so the same person isn't added twice by mistake.
    /// Ignores capitals, accents and extra spaces. `edited` keeps its own name without being asked.
    func sameName(in students: [Student], editing edited: Student? = nil) -> Student? {
        let key = Self.nameKey(name)
        guard !key.isEmpty, edited.map({ Self.nameKey($0.name) }) != key else { return nil }
        return students.first { $0 !== edited && Self.nameKey($0.name) == key }
    }

    private static func filled(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func nameKey(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
