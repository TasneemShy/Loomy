//
//  GregorianDates.swift
//  Loomy
//
//  Some regions, such as Saudi Arabia, set the iPhone to another calendar, whose months start on other days.
//  The Dashboard always counts and names Gregorian months, as the Sessions calendar and the CSV files do.
//

import Foundation

extension Calendar {
    /// Gregorian months in the user's time zone, whatever calendar the region uses.
    nonisolated static var gregorianMonths: Calendar { Calendar(identifier: .gregorian) }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// Like `.dateTime`, but always with Gregorian months and years.
    nonisolated static var gregorian: Date.FormatStyle { Date.FormatStyle(calendar: .gregorianMonths) }
}
