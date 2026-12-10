# Releasing Loomy (TestFlight)

The app is ready to archive: it has an app icon (light, dark and tinted), a privacy manifest
(`Loomy/PrivacyInfo.xcprivacy`: no tracking, no data collected, UserDefaults for its own settings),
and the Face ID usage text. What it still needs is an Apple Developer Program membership.

## Once you have a paid Apple Developer account

1. **Team.** In Xcode › Loomy target › Signing & Capabilities, check that the Team is your paid
   team and "Automatically manage signing" is on. The bundle id is `com.TasneemShy.Loomy`.
2. **App record.** In [App Store Connect](https://appstoreconnect.apple.com) › Apps › **+** › New App:
   platform iOS, name "Loomy" (or another free name), the same bundle id, SKU e.g. `loomy-ios`.
3. **Version and build.** `MARKETING_VERSION` is 1.0. Raise `CURRENT_PROJECT_VERSION` (the build
   number) by one for every upload; Settings › App Version shows both, e.g. "1.0 (2)".
4. **Archive.** In Xcode choose the destination **Any iOS Device (arm64)**, then Product › Archive.
5. **Upload.** In the Organizer: Distribute App › **TestFlight & App Store** › Upload.
   Xcode validates the icon, the privacy manifest and the signing on the way.
6. **Export compliance.** Loomy uses no encryption of its own (only Apple's system APIs), so answer
   "None of the algorithms mentioned above" when App Store Connect asks. To skip the question on every
   build, add `ITSAppUsesNonExemptEncryption = NO` to the target's Info settings.
7. **App Privacy.** In App Store Connect › App Privacy, answer **"No, we do not collect data from
   this app"**; this matches the privacy manifest.
8. **Testers.** TestFlight › Internal Testing: add yourself; the build appears in the TestFlight app
   on your iPhone after processing (usually 10–30 minutes). External testers need a short Beta App
   Review the first time.

## Before each release

- `./scripts/check.sh` passes (CI runs it on every PR).
- Try the app on a real iPhone: Face ID lock, Backup & Export to iCloud Drive, a PDF statement.
- Replace the placeholder app icon if a designed one is ready
  (`Loomy/Assets.xcassets/AppIcon.appiconset`: 1024×1024 PNGs without transparency, light, dark and tinted).
