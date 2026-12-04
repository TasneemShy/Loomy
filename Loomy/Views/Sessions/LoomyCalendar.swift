//
//  LoomyCalendar.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 26/04/2026.
//

import SwiftUI
import UIKit
import SwiftData

struct LoomyCalendar: UIViewRepresentable {
    @Query private var sessions: [Session]
    @Binding var selectedDate: Date
    
    // في ملف LoomyCalendar.swift
    func makeUIView(context: Context) -> UICalendarView {
        let calendarView = UICalendarView()
        calendarView.calendar = Calendar(identifier: .gregorian)
        
        calendarView.delegate = context.coordinator
        let selection = UICalendarSelectionSingleDate(delegate: context.coordinator)
        
        calendarView.selectionBehavior = selection
        context.coordinator.accent = UIColor(context.environment.theme.accent)
        calendarView.tintColor = context.coordinator.accent
        
        return calendarView
    }
    
    func updateUIView(_ uiView: UICalendarView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let accent = UIColor(context.environment.theme.accent)
        let days = Set(sessions.map { Calendar.current.dateComponents([.year, .month, .day], from: $0.date) })
        let accentChanged = accent != coordinator.accent
        guard accentChanged || days != coordinator.sessionDays else { return }
        // Redraw the dots that appeared or disappeared, or all of them when the theme changed.
        let changed = accentChanged ? days.union(coordinator.sessionDays) : days.symmetricDifference(coordinator.sessionDays)
        coordinator.accent = accent
        coordinator.sessionDays = days
        uiView.tintColor = accent
        uiView.reloadDecorations(forDateComponents: Array(changed), animated: false)
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
    
    class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
        var parent: LoomyCalendar
        /// Theme accent for the selection and session dots; set from the environment in updateUIView.
        var accent: UIColor = .tintColor
        /// Days that had a dot at the last update, to redraw only what changed.
        var sessionDays: Set<DateComponents> = []
        
        init(parent: LoomyCalendar) {
            self.parent = parent
        }
        
        // 1. الوظيفة اللي بتحدد وين نحط "النقطة"
        func calendarView(_ calendarView: UICalendarView, decorationFor dateComponents: DateComponents) -> UICalendarView.Decoration? {
            guard let date = dateComponents.date else { return nil }
            
            // فحص إذا في حصص بهذا اليوم
            let hasSession = parent.sessions.contains { session in
                Calendar.current.isDate(session.date, inSameDayAs: date)
            }
            
            if hasSession {
                // إذا في حصة، حط نقطة بلون التيفاني
                return .default(color: accent, size: .medium)
            }
            
            return nil
        }
        
        // 2. تحديث التاريخ المختار لما المستخدم يكبس
        func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
            if let date = dateComponents?.date {
                parent.selectedDate = date
            }
        }
    }
}
