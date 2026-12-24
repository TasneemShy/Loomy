//
//  AppLock.swift
//  Loomy
//
//  The optional app lock (R4.1, R4.2, design D4): Face ID / Touch ID with the iPhone passcode as fallback.
//  It locks whenever the app goes to the background and can never shut the user out.
//

import Foundation
import Observation

enum AuthenticationResult: Equatable {
    case success
    /// The user or the system closed the prompt; nothing to report.
    case cancelled
    /// The prompt could not show because the app was not in front; ask again when it is.
    case notInFront
    case failed
    /// The iPhone has no passcode, so nothing can unlock the app.
    case unavailable
}

enum Biometry: Equatable {
    case none, faceID, touchID, opticID

    var name: String? {
        switch self {
        case .none: nil
        case .faceID: String(localized: "Face ID")
        case .touchID: String(localized: "Touch ID")
        case .opticID: String(localized: "Optic ID")
        }
    }

    var symbolName: String {
        switch self {
        case .none: "lock.fill"
        case .faceID: "faceid"
        case .touchID: "touchid"
        case .opticID: "opticid"
        }
    }
}

protocol Authenticating {
    /// False when the iPhone has no passcode: then the lock could never be opened.
    var canAuthenticate: Bool { get }
    var biometry: Biometry { get }
    func authenticate(reason: String) async -> AuthenticationResult
}

@Observable
final class AppLock {
    /// Kept from earlier builds, which stored the Face ID switch under this name.
    static let enabledKey = "isFaceIDEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false
    /// True while Settings is asking to confirm before turning the lock on.
    private(set) var isTurningOn = false
    /// Shown on the lock screen after a failed attempt.
    private(set) var lockMessage: String?
    /// Shown under the Settings switch when it could not be turned on.
    private(set) var settingsMessage: String?
    /// False while the app is not in front (app switcher, Control Center, a system prompt).
    private(set) var isSceneActive = true
    /// Read when the app starts and each time it comes back, not on every redraw.
    private(set) var biometry: Biometry

    /// Set each time the app locks: the lock screen asks once by itself, after that it waits for a tap,
    /// so cancelling the prompt never brings it straight back.
    private var promptPending: Bool
    /// Counts trips to the background, so a prompt that finishes after one does not open the app.
    private var lockGeneration = 0

    @ObservationIgnored private let authenticator: Authenticating
    @ObservationIgnored private let defaults: UserDefaults

    init(authenticator: Authenticating = DeviceAuthenticator(), defaults: UserDefaults = .standard) {
        self.authenticator = authenticator
        self.defaults = defaults
        biometry = authenticator.biometry
        var enabled = defaults.bool(forKey: Self.enabledKey)
        if enabled && !authenticator.canAuthenticate {
            // The passcode was removed since the lock was turned on: locking now would shut the user out.
            enabled = false
            defaults.set(false, forKey: Self.enabledKey)
        }
        isEnabled = enabled
        isLocked = enabled
        promptPending = enabled
    }

    /// What unlocks the app on this iPhone, for buttons and explanations.
    var unlockMethodName: String {
        biometry.name ?? String(localized: "Passcode")
    }

    /// The lock screen or the privacy cover must be shown above everything.
    var hidesContent: Bool {
        isLocked || (isEnabled && !isSceneActive)
    }

    // MARK: - Scene changes

    func sceneDidEnterBackground() {
        isSceneActive = false
        lockGeneration += 1
        guard isEnabled else { return }
        isLocked = true
        promptPending = true
        lockMessage = nil
    }

    func sceneDidResignActive() {
        isSceneActive = false
    }

    /// The app is in front again (or just launched). Updates state right away, so a quick `.inactive`
    /// that follows is never overwritten, and returns the unlock prompt it started, if any.
    @discardableResult
    func sceneDidBecomeActive() -> Task<Void, Never>? {
        isSceneActive = true
        biometry = authenticator.biometry
        guard isLocked, promptPending, !isAuthenticating else { return nil }
        return Task { await unlock() }
    }

    // MARK: - Unlocking

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        promptPending = false
        guard authenticator.canAuthenticate else {
            turnOffBecauseNoPasscode()
            return
        }
        let generation = lockGeneration
        isAuthenticating = true
        let result = await authenticator.authenticate(reason: String(localized: "Unlock your students and payments"))
        isAuthenticating = false
        guard generation == lockGeneration else {
            // Locked again while asking. If the app is already back in front, its own prompt was skipped
            // because this one was still open: ask now.
            if promptPending && isSceneActive { await unlock() }
            return
        }
        switch result {
        case .success:
            isLocked = false
            lockMessage = nil
        case .cancelled:
            lockMessage = nil
        case .notInFront:
            promptPending = true
            lockMessage = nil
        case .failed:
            lockMessage = String(localized: "Couldn't confirm it's you. Try again.")
        case .unavailable:
            turnOffBecauseNoPasscode()
        }
    }

    // MARK: - Settings

    /// Turning the lock on asks to authenticate first, so only someone who can unlock it can switch it on.
    func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled, !isAuthenticating else { return }
        settingsMessage = nil
        guard enabled else {
            store(false)
            return
        }
        guard authenticator.canAuthenticate else {
            settingsMessage = Self.noPasscodeMessage
            return
        }
        let generation = lockGeneration
        isAuthenticating = true
        isTurningOn = true
        let result = await authenticator.authenticate(reason: String(localized: "Turn on App Lock"))
        isAuthenticating = false
        isTurningOn = false
        switch result {
        case .success:
            store(true)
            // The system prompt itself makes the scene inactive, so only a trip to the background counts as leaving.
            if generation != lockGeneration && !isSceneActive {
                // Left the app while confirming: it must come back locked.
                isLocked = true
                promptPending = true
            }
        case .cancelled, .notInFront:
            break
        case .failed:
            settingsMessage = String(localized: "Couldn't confirm it's you, so App Lock stays off.")
        case .unavailable:
            settingsMessage = Self.noPasscodeMessage
        }
    }

    private static var noPasscodeMessage: String {
        String(localized: "Set a device passcode in the Settings app to use App Lock.")
    }

    private func turnOffBecauseNoPasscode() {
        store(false)
        isLocked = false
        lockMessage = nil
        settingsMessage = String(localized: "App Lock was turned off because this device has no passcode.")
    }

    private func store(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
    }
}
