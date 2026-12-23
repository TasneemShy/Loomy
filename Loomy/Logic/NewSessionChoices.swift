//
//  NewSessionChoices.swift
//  Loomy
//
//  What New Session offers so a usual lesson takes a few taps: earlier sessions to repeat, recent
//  students first, and their usual subject.
//

import Foundation
import SwiftData

enum SessionRepeats {
    /// What makes two sessions the same lesson. The length is left out: the latest one is offered.
    private struct Lesson: Hashable {
        let subject: PersistentIdentifier
        let students: Set<PersistentIdentifier>
        let isOnline: Bool
    }

    /// The latest session of each different lesson, newest first; only those with `student` when there is one.
    /// Sessions that lost their subject or have no students have nothing to repeat.
    static func recent(_ sessions: [Session], with student: Student? = nil, limit: Int = 5) -> [Session] {
        var seen = Set<Lesson>()
        var result: [Session] = []
        for session in sessions.sorted(by: { $0.date > $1.date }) where result.count < limit {
            let students = Set(session.attendanceRecords.compactMap { $0.student?.persistentModelID })
            guard let subject = session.subject, !students.isEmpty else { continue }
            if let student, !students.contains(student.persistentModelID) { continue }
            let lesson = Lesson(subject: subject.persistentModelID, students: students, isOnline: session.isOnline)
            if seen.insert(lesson).inserted { result.append(session) }
        }
        return result
    }

    /// Each student's amounts for a repeat: a price set by hand is kept, a standard one follows today's rates,
    /// and what was paid is never copied.
    static func amounts(repeating session: Session) -> [PersistentIdentifier: SessionAmountsDraft] {
        var result: [PersistentIdentifier: SessionAmountsDraft] = [:]
        for record in session.attendanceRecords {
            guard let student = record.student else { continue }
            result[student.persistentModelID] = record.isCustomPrice
                ? SessionAmountsDraft(price: record.agreedAmount) : SessionAmountsDraft()
        }
        return result
    }
}

enum StudentChoices {
    /// Students shown before "Show All", so prices and Save stay close however many there are.
    static let shortListCount = 5

    /// Latest session first, then by name.
    static func recentFirst(_ students: [Student]) -> [Student] {
        // Worked out once per student, not once per comparison.
        let dated: [(student: Student, latest: Date)] = students.map { student in
            (student, student.attendanceRecords.compactMap { $0.session?.date }.max() ?? .distantPast)
        }
        let sorted = dated.sorted { a, b in
            if a.latest != b.latest { return a.latest > b.latest }
            return a.student.name.localizedStandardCompare(b.student.name) == .orderedAscending
        }
        return sorted.map(\.student)
    }

    /// The rows to show from `students`: those matching a search, or the first few. Chosen students from further
    /// down come before those, right under the search box they were found with.
    static func shown(
        _ students: [Student], chosen: Set<PersistentIdentifier>, search: String, showsAll: Bool
    ) -> [Student] {
        let wanted = search.trimmingCharacters(in: .whitespaces)
        if !wanted.isEmpty { return StudentRows.matching(students, search: wanted) }
        if showsAll { return students }
        let isChosen = { (student: Student) in chosen.contains(student.persistentModelID) }
        return students.dropFirst(shortListCount).filter(isChosen) + students.prefix(shortListCount)
    }
}

enum UsualSubject {
    /// The subject New Session shows once `students` are chosen. `suggested` is what this filled in before:
    /// it follows the students, while a subject the tutor picked stays.
    static func subject(current: Subject?, suggested: Subject?, students: [Student]) -> Subject? {
        if let current, current !== suggested || students.contains(where: { $0.usualSubject === current }) {
            return current
        }
        return students.lazy.compactMap(\.usualSubject).first
    }
}
