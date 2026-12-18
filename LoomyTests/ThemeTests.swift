import Foundation
import Testing
@testable import Loomy

/// Every palette in both appearances must meet WCAG 2.1 AA (requirement R1.3).
struct ThemeContrastTests {
    static let cases: [(ThemePalette, Bool)] = ThemePalette.allCases.flatMap { [($0, false), ($0, true)] }

    /// Every text-capable token on either backdrop and on its own badge fill: 4.5:1.
    @Test(arguments: cases)
    func textIsReadable(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        let textTokens: [(String, RGB)] = [
            ("text", colors.text), ("secondaryText", colors.secondaryText), ("accent", colors.accent),
            ("success", colors.success), ("danger", colors.danger), ("info", colors.info),
            ("online", colors.online), ("offline", colors.offline), ("solo", colors.solo),
            ("group", colors.group), ("school", colors.school), ("university", colors.university),
        ]
        for (name, token) in textTokens {
            #expect(token.contrast(with: colors.surface) >= 4.5, "\(name) on surface, \(palette) \(isDark ? "dark" : "light")")
            #expect(token.contrast(with: colors.background) >= 4.5, "\(name) on background, \(palette) \(isDark ? "dark" : "light")")
            // Badges ("Settled", "Need", category chips) draw text on a fill of the same color.
            if !["text", "accent"].contains(name) {
                let badge = colors.surface.overlaid(with: token, opacity: ThemeColors.badgeFillOpacity)
                #expect(token.contrast(with: badge) >= 4.5, "\(name) on its badge fill, \(palette) \(isDark ? "dark" : "light")")
            }
        }
    }

    /// iOS "Increase Contrast": every text token reaches 7:1 (WCAG AAA) everywhere it is drawn.
    @Test(arguments: cases)
    func increasedContrastReachesAAA(palette: ThemePalette, isDark: Bool) {
        let normal = palette.colors(isDark: isDark)
        let colors = normal.increasedContrast()
        let ratio = ThemeColors.increasedContrastRatio
        let tokens: [(String, RGB, Bool)] = [
            ("text", colors.text, false), ("secondaryText", colors.secondaryText, true), ("accent", colors.accent, false),
            ("success", colors.success, true), ("danger", colors.danger, true), ("info", colors.info, true),
            ("online", colors.online, true), ("offline", colors.offline, true), ("solo", colors.solo, true),
            ("group", colors.group, true), ("school", colors.school, true), ("university", colors.university, true),
        ]
        let where_ = "\(palette) \(isDark ? "dark" : "light")"
        for (name, token, onBadge) in tokens {
            #expect(token.contrast(with: colors.surface) >= ratio, "\(name) on surface, \(where_)")
            #expect(token.contrast(with: colors.background) >= ratio, "\(name) on background, \(where_)")
            if onBadge {
                let badge = colors.surface.overlaid(with: token, opacity: ThemeColors.badgeFillOpacity)
                #expect(token.contrast(with: badge) >= ratio, "\(name) on its badge fill, \(where_)")
            }
        }
        #expect(colors.onAccent.contrast(with: colors.accent) >= ratio, "onAccent on accent, \(where_)")
        // The palette keeps its backgrounds, so it still looks like itself.
        #expect(colors.background == normal.background)
        #expect(colors.surface == normal.surface)
    }

    /// Captions and amounts are the smallest text in the app, so they get more than the AA minimum.
    @Test(arguments: cases)
    func smallTextHasRoomToSpare(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        #expect(colors.secondaryText.contrast(with: colors.surface) >= 5.5)
        #expect(colors.secondaryText.contrast(with: colors.background) >= 5.5)
    }

    /// Easy on the eyes: dark mode is dark grey with off-white text, not near-black with white.
    @Test(arguments: ThemePalette.allCases)
    func darkModeDoesNotGlare(palette: ThemePalette) {
        let colors = palette.colors(isDark: true)
        #expect(colors.background.contrast(with: RGB(0x000000)) >= 1.15)
        #expect(colors.text.contrast(with: colors.background) <= 16)
    }

    @Test(arguments: cases)
    func textOnFilledAccentIsReadable(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        #expect(colors.onAccent.contrast(with: colors.accent) >= 4.5)
    }

    /// Cards must be told apart from the screen behind them by more than color alone would suggest.
    @Test(arguments: cases)
    func surfaceDiffersFromBackground(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        #expect(colors.surface != colors.background)
    }

    @Test(arguments: cases)
    func appearanceMatchesItsName(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        #expect((colors.background.luminance < colors.text.luminance) == isDark)
    }

    @Test func contrastMatchesWCAGReferenceValues() {
        #expect(abs(RGB(0x000000).contrast(with: RGB(0xFFFFFF)) - 21) < 0.001)
        #expect(abs(RGB(0x777777).contrast(with: RGB(0xFFFFFF)) - 4.48) < 0.01)
        #expect(RGB(0x123456).contrast(with: RGB(0x123456)) == 1)
    }
}

struct ThemeSettingsMigrationTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "loomy-theme-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test(arguments: [
        ("System", ThemePalette.loomy, Appearance.system),
        ("Light", .loomy, .light),
        ("Dark", .loomy, .dark),
        ("Oceanic", .oceanic, .light),
        ("Berry", .berry, .dark),
        ("Earth", .earth, .dark),
        ("Naval", .naval, .light),
        ("Misty", .misty, .light),
        ("Noir", .loomy, .dark),
        ("Nature", .loomy, .light),
        ("Something unknown", .loomy, .system),
    ])
    func movesTheOldSettingToPaletteAndAppearance(legacy: String, palette: ThemePalette, appearance: Appearance) {
        let defaults = makeDefaults()
        defaults.set(legacy, forKey: ThemeSettings.legacyKey)

        ThemeSettings.migrateLegacyTheme(in: defaults)

        #expect(defaults.string(forKey: ThemeSettings.paletteKey) == palette.rawValue)
        #expect(defaults.string(forKey: ThemeSettings.appearanceKey) == appearance.rawValue)
        #expect(defaults.string(forKey: ThemeSettings.legacyKey) == nil)
    }

    @Test func leavesNewSettingsAloneWhenTheOldKeyIsGone() {
        let defaults = makeDefaults()
        defaults.set(ThemePalette.berry.rawValue, forKey: ThemeSettings.paletteKey)

        ThemeSettings.migrateLegacyTheme(in: defaults)

        #expect(defaults.string(forKey: ThemeSettings.paletteKey) == "berry")
        #expect(defaults.string(forKey: ThemeSettings.appearanceKey) == nil)
    }

    @Test func neverOverwritesAChoiceMadeWithTheNewSettings() {
        let defaults = makeDefaults()
        defaults.set("Noir", forKey: ThemeSettings.legacyKey)
        defaults.set(Appearance.light.rawValue, forKey: ThemeSettings.appearanceKey)

        ThemeSettings.migrateLegacyTheme(in: defaults)

        #expect(defaults.string(forKey: ThemeSettings.appearanceKey) == "light")
        #expect(defaults.string(forKey: ThemeSettings.paletteKey) == nil)
        #expect(defaults.string(forKey: ThemeSettings.legacyKey) == nil)
    }
}
