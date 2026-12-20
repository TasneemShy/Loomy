//
//  ListRows.swift
//  Loomy
//
//  The rows the Sessions and Students lists show, and deleting the swiped ones.
//  Swipe offsets count the rows on screen, so a delete always takes the same array the rows were drawn from.
//

import Foundation
import SwiftData

enum SessionRows {
    /// The sessions on `day`, in the chosen order.
    static func rows(of sessions: [Session], on day: Date, sortedBy option: SessionSortOption) -> [Session] {
        var result = sessions.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
        switch option {
        case .date:
            // بما أنهم بنفس اليوم، الترتيب هنا سيكون حسب "الوقت" (الساعة)
            result.sort { $0.date > $1.date }
        case .subject:
            result.sort { ($0.subject?.name ?? "Z") < ($1.subject?.name ?? "Z") }
        case .online:
            result.sort { ($0.isOnline ? 0 : 1) > ($1.isOnline ? 0 : 1) }
        }
        return result
    }
}

enum StudentRows {
    /// iOS adds invisible direction marks when the Arabic or Hebrew keyboard is used; a search would count them as letters.
    private static func withoutDirectionMarks(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !$0.properties.isBidiControl }))
    }

    /// The students matching `search`, in the chosen order.
    static func rows(of students: [Student], matching search: String, sortedBy option: SortOption) -> [Student] {
        let wanted = withoutDirectionMarks(search)
        var result = students.filter { student in
            wanted.isEmpty || withoutDirectionMarks(student.name).localizedCaseInsensitiveContains(wanted)
        }
        switch option {
        case .name:
            result.sort { $0.name < $1.name }
        case .debt:
            // المدينون (الرصيد السالب الأقل) أولاً
            result.sort { $0.balance < $1.balance }
        case .recent:
            // الأحدث تاريخاً في الحصص يظهر أولاً
            result.sort { (s1, s2) -> Bool in
                let date1 = s1.attendanceRecords.compactMap { $0.session?.date }.max() ?? .distantPast
                let date2 = s2.attendanceRecords.compactMap { $0.session?.date }.max() ?? .distantPast
                return date1 > date2
            }
        }
        return result
    }

    /// The subject of the student's latest session, whose level the row shows; nil when it was deleted.
    /// Sessions at the same time go by subject name, so the badge doesn't change from one launch to the next.
    static func latestSubject(of student: Student) -> Subject? {
        student.attendanceRecords.compactMap(\.session).min { a, b in
            if a.date != b.date { return a.date > b.date }
            guard let first = a.subject, let second = b.subject else { return a.subject != nil && b.subject == nil }
            if first.name != second.name { return first.name < second.name }
            return first.isUniversity && !second.isUniversity
        }?.subject
    }

    /// `rows` grouped by first letter for the A to Z list.
    static func sections(of rows: [Student]) -> [(key: Character, value: [Student])] {
        let grouped = Dictionary(grouping: rows) { student in
            student.name.first?.uppercased().first ?? "#"
        }
        return grouped.sorted { $0.key < $1.key }
    }

    static func delete(at offsets: IndexSet, from rows: [Student], in context: ModelContext) {
        for index in offsets {
            context.delete(rows[index])
        }
    }
}
