//
//  AppLockTests.swift
//  LoomyTests
//

import Foundation
import Testing
@testable import Loomy

/// Answers the way the test says, and counts how often it was asked.
private final class FakeAuthenticator: Authenticating {
    var canAuthenticate = true
    var biometry: Biometry = .faceID
    var results: [AuthenticationResult] = []
    private(set) var asked = 0
    /// Runs while the prompt is "open", to simulate things happening meanwhile.
    var whileAsking: (() -> Void)?

    func authenticate(reason: String) async -> AuthenticationResult {
        asked += 1
        whileAsking?()
        return results.isEmpty ? .success : results.removeFirst()
    }
}

@MainActor
struct AppLockTests {
    private let defaults: UserDefaults
    private let auth = FakeAuthenticator()

    init() throws {
        let suite = "AppLockTests-\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
    }

    private func makeLock(enabled: Bool) -> AppLock {
        defaults.set(enabled, forKey: AppLock.enabledKey)
        return AppLock(authenticator: auth, defaults: defaults)
    }

    // MARK: - Launch

    @Test func offByDefaultAndNeverLocks() async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        #expect(!lock.isEnabled && !lock.isLocked)
        lock.sceneDidEnterBackground()
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked && !lock.hidesContent)
        #expect(auth.asked == 0)
    }

    @Test func startsLockedAndAsksOnceAtLaunch() async {
        let lock = makeLock(enabled: true)
        #expect(lock.isLocked && lock.hidesContent)
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked)
        #expect(auth.asked == 1)
    }

    /// R4.1: removing the iPhone passcode must not leave the user locked out.
    @Test func neverLocksOutWhenThePasscodeWasRemoved() async {
        auth.canAuthenticate = false
        let lock = makeLock(enabled: true)
        #expect(!lock.isEnabled && !lock.isLocked)
        #expect(defaults.bool(forKey: AppLock.enabledKey) == false)
        await lock.sceneDidBecomeActive()?.value
        #expect(auth.asked == 0)
    }

    @Test func passcodeRemovedWhileRunningUnlocksAndTurnsOff() async {
        let lock = makeLock(enabled: true)
        auth.canAuthenticate = false
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked && !lock.isEnabled)
        #expect(lock.settingsMessage != nil)

        auth.canAuthenticate = true
        auth.results = [.unavailable]
        let other = makeLock(enabled: true)
        await other.sceneDidBecomeActive()?.value
        #expect(!other.isLocked && !other.isEnabled)
    }

    // MARK: - Background

    /// R4.2: the app locks again after going to the background.
    @Test func locksAgainAfterTheBackground() async {
        let lock = makeLock(enabled: true)
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked)

        lock.sceneDidResignActive()
        #expect(!lock.isLocked)
        #expect(lock.hidesContent)  // the app switcher shows the cover, not the data

        lock.sceneDidEnterBackground()
        #expect(lock.isLocked)
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked)
        #expect(auth.asked == 2)
    }

    @Test func aShortTripToControlCenterDoesNotLock() async {
        let lock = makeLock(enabled: true)
        await lock.sceneDidBecomeActive()?.value
        lock.sceneDidResignActive()
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked && !lock.hidesContent)
        #expect(auth.asked == 1)
    }

    // MARK: - Failing and cancelling

    @Test func cancellingWaitsForATapInsteadOfAskingAgain() async {
        let lock = makeLock(enabled: true)
        auth.results = [.cancelled]
        await lock.sceneDidBecomeActive()?.value
        #expect(lock.isLocked)
        #expect(lock.lockMessage == nil)

        // Closing the prompt makes the scene active again; that must not reopen it.
        lock.sceneDidResignActive()
        await lock.sceneDidBecomeActive()?.value
        #expect(auth.asked == 1)

        await lock.unlock()
        #expect(!lock.isLocked)
        #expect(auth.asked == 2)
    }

    @Test func aFailedAttemptSaysSoAndStaysLocked() async {
        let lock = makeLock(enabled: true)
        auth.results = [.failed]
        await lock.sceneDidBecomeActive()?.value
        #expect(lock.isLocked)
        #expect(lock.lockMessage != nil)

        await lock.unlock()
        #expect(!lock.isLocked)
        #expect(lock.lockMessage == nil)
    }

    @Test func anUnlockThatFinishesAfterTheAppLockedAgainDoesNotOpenIt() async {
        let lock = makeLock(enabled: true)
        auth.whileAsking = { [unowned lock] in lock.sceneDidEnterBackground() }
        await lock.sceneDidBecomeActive()?.value
        #expect(lock.isLocked)
    }

    // MARK: - Settings

    @Test func turningOnAsksFirstAndKeepsTheAppOpen() async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        await lock.setEnabled(true)
        #expect(lock.isEnabled && !lock.isLocked)
        #expect(defaults.bool(forKey: AppLock.enabledKey))
        #expect(auth.asked == 1)
    }

    @Test(arguments: [AuthenticationResult.cancelled, .failed, .unavailable])
    func turningOnStaysOffUnlessConfirmed(result: AuthenticationResult) async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        auth.results = [result]
        await lock.setEnabled(true)
        #expect(!lock.isEnabled)
        #expect(defaults.bool(forKey: AppLock.enabledKey) == false)
        #expect((lock.settingsMessage == nil) == (result == .cancelled))
    }

    @Test func cannotTurnOnWithoutAPasscode() async {
        auth.canAuthenticate = false
        let lock = AppLock(authenticator: auth, defaults: defaults)
        await lock.setEnabled(true)
        #expect(!lock.isEnabled)
        #expect(lock.settingsMessage != nil)
        #expect(auth.asked == 0)
    }

    @Test func turningOffStopsLocking() async {
        let lock = makeLock(enabled: true)
        await lock.sceneDidBecomeActive()?.value
        await lock.setEnabled(false)
        #expect(!lock.isEnabled)
        #expect(defaults.bool(forKey: AppLock.enabledKey) == false)
        lock.sceneDidEnterBackground()
        #expect(!lock.isLocked)
    }

    @Test func namesTheUnlockMethodAndNoticesChanges() {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        #expect(lock.unlockMethodName == "Face ID")
        auth.biometry = .none
        #expect(lock.unlockMethodName == "Face ID")  // read once, not on every redraw
        lock.sceneDidBecomeActive()
        #expect(lock.unlockMethodName == "Passcode")
        #expect(lock.biometry.symbolName == "lock.fill")
    }

    // MARK: - Review cases

    @Test func goingInactiveRightAfterBecomingActiveKeepsTheCover() async {
        let lock = makeLock(enabled: true)
        await lock.sceneDidBecomeActive()?.value
        lock.sceneDidResignActive()
        let prompt = lock.sceneDidBecomeActive()
        lock.sceneDidResignActive()       // before anything else runs
        await prompt?.value
        #expect(lock.hidesContent)
    }

    @Test func aPromptThatCouldNotShowIsAskedAgainOnReturn() async {
        let lock = makeLock(enabled: true)
        auth.results = [.notInFront]
        await lock.sceneDidBecomeActive()?.value
        #expect(lock.isLocked)
        #expect(lock.lockMessage == nil)

        lock.sceneDidResignActive()
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked)
        #expect(auth.asked == 2)
    }

    @Test func relockingWhileAPromptIsOpenAsksAgainOnReturn() async {
        let lock = makeLock(enabled: true)
        auth.results = [.cancelled, .success]
        auth.whileAsking = { [unowned lock] in
            guard self.auth.asked == 1 else { return }
            lock.sceneDidEnterBackground()
            // Back in front while the first prompt is still open: its own prompt is skipped.
            #expect(lock.sceneDidBecomeActive() == nil)
        }
        await lock.sceneDidBecomeActive()?.value
        #expect(auth.asked == 2)
        #expect(!lock.isLocked)
    }

    @Test func turningOnThenLeavingBeforeConfirmingComesBackLocked() async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        auth.whileAsking = { [unowned lock] in
            if self.auth.asked == 1 { lock.sceneDidEnterBackground() }
        }
        await lock.setEnabled(true)
        #expect(lock.isEnabled)
        #expect(lock.isLocked)
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.isLocked)
        #expect(auth.asked == 2)
    }

    /// The Face ID prompt makes the scene inactive while it shows; that is not leaving the app.
    @Test func turningOnAsksOnlyOnce() async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        auth.whileAsking = { [unowned lock] in lock.sceneDidResignActive() }
        await lock.setEnabled(true)
        #expect(lock.isEnabled && !lock.isLocked)
        await lock.sceneDidBecomeActive()?.value
        #expect(!lock.hidesContent)
        #expect(auth.asked == 1)
    }

    @Test func theSwitchShowsOnWhileConfirming() async {
        let lock = AppLock(authenticator: auth, defaults: defaults)
        var sawTurningOn = false
        auth.whileAsking = { [unowned lock] in sawTurningOn = lock.isTurningOn }
        await lock.setEnabled(true)
        #expect(sawTurningOn)
        #expect(!lock.isTurningOn)
    }
}
