//
//  SubjectDraft.swift
//  Loomy
//
//  What is typed on the New and Edit Subject pages, checked before it reaches a Subject.
//

import Foundation

struct SubjectDraft: Equatable {
    var name = ""
    var isUniversity = true
    var offlineSolo = ""
    var onlineSolo = ""
    var offlineGroup = ""
    var onlineGroup = ""

    /// The name without spaces around it; nil when nothing is left.
    var validName: String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// An hourly price as typed: an empty field is 0 (the field shows "0"), anything that is not a price is nil.
    static func rate(_ text: String, locale: Locale = .current) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        guard let price = Money.parse(trimmed, locale: locale), price >= 0 else { return nil }
        return Money.double(Money.rounded(price))
    }

    func hasValidRates(locale: Locale = .current) -> Bool {
        [offlineSolo, onlineSolo, offlineGroup, onlineGroup].allSatisfy { Self.rate($0, locale: locale) != nil }
    }
}

extension SubjectDraft {
    init(_ subject: Subject, locale: Locale = .current) {
        func text(_ rate: Double) -> String { Money.editingText(Money.decimal(rate), locale: locale) }
        self.init(
            name: subject.name,
            isUniversity: subject.isUniversity,
            offlineSolo: text(subject.offlineSoloRate),
            onlineSolo: text(subject.onlineSoloRate),
            offlineGroup: text(subject.offlineGroupRate),
            onlineGroup: text(subject.onlineGroupRate)
        )
    }

    /// A new subject, or nil while the name is empty or a price can't be read.
    func makeSubject(locale: Locale = .current) -> Subject? {
        guard let validName,
              let offlineSolo = Self.rate(offlineSolo, locale: locale),
              let onlineSolo = Self.rate(onlineSolo, locale: locale),
              let offlineGroup = Self.rate(offlineGroup, locale: locale),
              let onlineGroup = Self.rate(onlineGroup, locale: locale) else { return nil }
        return Subject(name: validName, offlineSolo: offlineSolo, onlineSolo: onlineSolo,
                       offlineGroup: offlineGroup, onlineGroup: onlineGroup, isUniversity: isUniversity)
    }

    /// Writes the fields that changed. An empty name or a price that can't be read leaves the old value.
    func apply(to subject: Subject, locale: Locale = .current) {
        let saved = SubjectDraft(subject, locale: locale)
        if let validName, validName != subject.name { subject.name = validName }
        if isUniversity != saved.isUniversity { subject.isUniversity = isUniversity }

        func write(_ field: KeyPath<SubjectDraft, String>, to rate: ReferenceWritableKeyPath<Subject, Double>) {
            guard self[keyPath: field] != saved[keyPath: field],
                  let value = Self.rate(self[keyPath: field], locale: locale) else { return }
            subject[keyPath: rate] = value
        }
        write(\.offlineSolo, to: \.offlineSoloRate)
        write(\.onlineSolo, to: \.onlineSoloRate)
        write(\.offlineGroup, to: \.offlineGroupRate)
        write(\.onlineGroup, to: \.onlineGroupRate)
    }
}
