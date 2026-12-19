//
//  GregorianDates.swift
//  Loomy
//
//  Some regions, such as Saudi Arabia, set the iPhone to another calendar, whose months start on other days.
//  Loomy counts and shows Gregorian dates everywhere, so every screen, the PDF and the CSV files agree.
//

import Foundation

extension Calendar {
    /// The Gregorian calendar in the user's time zone and language, with the week starting on their usual day.
    nonisolated static var gregorianMonths: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Like `.dateTime`, but always with Gregorian months and years.
    nonisolated static var gregorian: Date.FormatStyle { Date.FormatStyle(calendar: .gregorianMonths) }

    /// Like `formatted(date:time:)`, but always Gregorian. Use this for every date shown.
    nonisolated static func gregorian(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> Date.FormatStyle {
        Date.FormatStyle(date: date, time: time, calendar: .gregorianMonths)
    }
}
