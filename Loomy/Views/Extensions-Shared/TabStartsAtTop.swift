//
//  TabStartsAtTop.swift
//  Loomy
//
//  Coming back to a tab shows its page from the top again.
//

import SwiftUI
import UIKit

enum AppTab: Hashable {
    case dashboard, students, sessions, subjects, settings
}

extension EnvironmentValues {
    /// The tab on screen; set by `ContentView`.
    @Entry var selectedTab: AppTab = .dashboard
}

extension View {
    /// Put on a tab's main ScrollView, List or Form. Only the scroll position resets:
    /// the sort order, search text, chosen day and any open detail page stay as they were.
    func startsAtTop(in tab: AppTab) -> some View {
        modifier(StartsAtTop(tab: tab))
    }
}

private struct StartsAtTop: ViewModifier {
    @Environment(\.selectedTab) private var selectedTab
    let tab: AppTab

    func body(content: Content) -> some View {
        content.background(ScrollResetter(isSelected: selectedTab == tab).accessibilityHidden(true))
    }
}

/// Scrolls the page it sits behind to the top once its tab is left and off the screen.
/// UIKit, because SwiftUI's `ScrollPosition` does nothing on List and Form and leaves the large title collapsed.
private struct ScrollResetter: UIViewRepresentable {
    let isSelected: Bool

    func makeUIView(context: Context) -> ResetterView {
        let view = ResetterView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: ResetterView, context: Context) {
        view.isSelected = isSelected
    }
}

private final class ResetterView: UIView {
    var isSelected = false {
        didSet {
            guard oldValue != isSelected else { return }
            // Coming back before the fade finished: leave the page alone.
            needsReset = !isSelected
            resetIfOffScreen()
        }
    }
    private var needsReset = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        resetIfOffScreen()
    }

    /// iOS fades the old tab out; moving it during the fade shows it jumping behind the new page.
    private func resetIfOffScreen() {
        guard needsReset, window == nil else { return }
        needsReset = false
        Self.scrollToTop(from: self)
    }

    private static func scrollToTop(from view: UIView) {
        guard let scrollView = pageScrollView(around: view) else { return }
        // Stop a scroll that is still gliding, or it would carry on from the new place.
        scrollView.setContentOffset(scrollView.contentOffset, animated: false)
        // Pulling past the top opens the large title (and the search field); then rest at the real top.
        let largeTitleRoom: CGFloat = 200
        scrollView.contentOffset.y = -scrollView.adjustedContentInset.top - largeTitleRoom
        scrollView.rootView.layoutIfNeeded()
        scrollView.contentOffset.y = -scrollView.adjustedContentInset.top
    }

    /// The closest scroll view that shares an ancestor with `view`: the page's own ScrollView, List or Form.
    private static func pageScrollView(around view: UIView) -> UIScrollView? {
        var ancestor = view.superview
        while let current = ancestor {
            if let found = firstScrollView(in: current) { return found }
            ancestor = current.superview
        }
        return nil
    }

    /// Level by level, so the page is found before anything that scrolls inside it, like the calendar.
    private static func firstScrollView(in root: UIView) -> UIScrollView? {
        var level = [root]
        while !level.isEmpty {
            if let found = level.lazy.compactMap({ $0 as? UIScrollView }).first { return found }
            level = level.flatMap(\.subviews)
        }
        return nil
    }
}

private extension UIView {
    /// The top of the tree this view is in; off screen there is no window to ask.
    var rootView: UIView { superview?.rootView ?? self }
}
