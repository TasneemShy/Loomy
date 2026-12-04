import Foundation
import Testing
@testable import Loomy

/// Every palette in both appearances must meet WCAG 2.1 AA (requirement R1.3).
struct ThemeContrastTests {
    static let cases: [(ThemePalette, Bool)] = ThemePalette.allCases.flatMap { [($0, false), ($0, true)] }

    /// Text on either backdrop: 4.5:1.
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
            // Status and category colors appear as text on cards; on the bare background they are icons and chart marks.
            let onBackground = ["text", "secondaryText", "accent"].contains(name) ? 4.5 : 3.0
            #expect(token.contrast(with: colors.surface) >= 4.5, "\(name) on surface, \(palette) \(isDark ? "dark" : "light")")
            #expect(token.contrast(with: colors.background) >= onBackground, "\(name) on background, \(palette) \(isDark ? "dark" : "light")")
            if !["text", "secondaryText", "accent"].contains(name) {
                let badge = colors.surface.overlaid(with: token, opacity: ThemeColors.badgeFillOpacity)
                #expect(token.contrast(with: badge) >= 4.5, "\(name) on its badge fill, \(palette) \(isDark ? "dark" : "light")")
            }
        }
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
