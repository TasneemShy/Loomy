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
        // The SwiftUI card behind it draws the background and the rounded corners.
        calendarView.backgroundColor = .clear
        // Let SwiftUI decide the width, so padding around the calendar is respected.
        calendarView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        calendarView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        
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
        let days = Set(sessions.map { Calendar.gregorianMonths.dateComponents([.year, .month, .day], from: $0.date) })
        let accentChanged = accent != coordinator.accent
        guard accentChanged || days != coordinator.sessionDays else { return }
        // Redraw the dots that appeared or disappeared, or all of them when the theme changed.
        let changed = accentChanged ? days.union(coordinator.sessionDays) : days.symmetricDifference(coordinator.sessionDays)
        coordinator.accent = accent
        coordinator.sessionDays = days
        uiView.tintColor = accent
        uiView.reloadDecorations(forDateComponents: Array(changed), animated: false)
    }
    
    /// Takes the width SwiftUI offers and reports the height the calendar needs at that width.
    /// Without this UICalendarView keeps its own wider size and overflows its card.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let fitting = uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        return CGSize(width: width, height: fitting.height)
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
        
        /// The calendar's own dot, but VoiceOver reads what it means instead of the symbol's name.
        private static let dot: UIImage? = {
            let image = UIImage(systemName: "circlebadge.fill")
            image?.accessibilityLabel = String(localized: "Has sessions")
            return image
        }()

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
                return .image(Self.dot, color: accent, size: .medium)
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
