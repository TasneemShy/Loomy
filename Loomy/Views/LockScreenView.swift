//
//  LockScreenView.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 10/05/2026.
//
//  What the app lock shows (R4.1, R4.2): the lock screen while locked, and a plain cover while the
//  app is in the app switcher, so students and money never show there.
//

import SwiftUI
import UIKit

/// The lock screen, or the privacy cover while the app is not in front.
struct LockLayer: View {
    let lock: AppLock

    var body: some View {
        if lock.isLocked {
            LockScreenView(lock: lock)
        } else if lock.hidesContent {
            PrivacyCover()
        }
    }
}

struct LockScreenView: View {
    let lock: AppLock

    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 60

    var body: some View {
        GeometryReader { proxy in
            // Scrolls only when the largest text sizes no longer fit.
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: lock.biometry.symbolName)
                        .font(.system(size: iconSize))
                        .foregroundStyle(theme.accent)
                        .accessibilityHidden(true)

                    Text("Loomy is locked")
                        .font(.title2.bold())
                        .foregroundStyle(theme.text)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)

                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        Text("Unlock with \(lock.unlockMethodName)")
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(theme.onAccent)
                    .disabled(lock.isAuthenticating)

                    if let message = lock.lockMessage {
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(theme.danger)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(32)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(theme.background)
        .onChange(of: lock.lockMessage) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
    }
}

/// Covers the app in the app switcher.
private struct PrivacyCover: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Image(systemName: "lock.fill")
            .font(.largeTitle)
            .foregroundStyle(theme.secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.background)
            .accessibilityLabel("Loomy is hidden")
    }
}

/// Shows `LockLayer` in its own window above the app, so it also covers open sheets, menus and alerts,
/// and the app keeps its place (and any half-filled form) underneath.
@MainActor @Observable
final class LockWindow {
    /// False when no window could be made; the app then shows the same layer over its own content.
    private(set) var isShowing = false
    @ObservationIgnored private var window: UIWindow?
    @ObservationIgnored private weak var previousKeyWindow: UIWindow?

    func update(for lock: AppLock) {
        if lock.isLocked {
            // A keyboard sits above every window; close it once the app is really locked
            // (not for the cover, so a quick look at Control Center keeps the typing going).
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
        if lock.hidesContent { show(lock) } else { hide() }
    }

    private func show(_ lock: AppLock) {
        guard window == nil, let scene = Self.scene else { return }
        previousKeyWindow = scene.keyWindow
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        let host = UIHostingController(rootView: LockLayer(lock: lock).loomyThemeRoot())
        host.view.backgroundColor = .clear
        // VoiceOver and Switch Control stay inside the lock; sheets below cannot be read or used.
        host.view.accessibilityViewIsModal = true
        window.rootViewController = host
        window.makeKeyAndVisible()
        self.window = window
        isShowing = true
        UIAccessibility.post(notification: .screenChanged, argument: host.view)
    }

    private func hide() {
        guard let window else { return }
        window.isHidden = true
        self.window = nil
        isShowing = false
        previousKeyWindow?.makeKey()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private static var scene: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first { $0.activationState == .foregroundInactive }
            ?? scenes.first
    }
}
