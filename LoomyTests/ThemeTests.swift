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
            ("online", colors.online), ("inPerson", colors.inPerson),
            ("school", colors.school), ("university", colors.university),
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
            ("online", colors.online, true), ("inPerson", colors.inPerson, true),
            ("school", colors.school, true), ("university", colors.university, true),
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

    /// Readable is not enough: a button must not look like an unpaid amount, nor University like School.
    /// 20 (CIE76) is well past "a slightly different shade".
    @Test(arguments: cases)
    func meaningfulColorsDoNotLookAlike(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        let where_ = "\(palette) \(isDark ? "dark" : "light")"
        for (name, token) in [("danger", colors.danger), ("school", colors.school), ("university", colors.university)] {
            #expect(colors.accent.difference(from: token) >= 20, "accent looks like \(name), \(where_)")
        }
        #expect(colors.university.difference(from: colors.school) >= 20, "university looks like school, \(where_)")
        #expect(colors.success.difference(from: colors.danger) >= 20, "success looks like danger, \(where_)")
        #expect(colors.school.difference(from: colors.danger) >= 20, "school looks like danger, \(where_)")
        #expect(colors.inPerson.difference(from: colors.online) >= 20, "in person looks like online, \(where_)")
        #expect(colors.inPerson.difference(from: colors.secondaryText) >= 20, "in person looks like the group size, \(where_)")
        #expect(colors.inPerson.difference(from: colors.success) >= 20, "in person looks like paid, \(where_)")
    }

    @Test(arguments: cases)
    func chartSlicesAreVisibleAndDistinct(palette: ThemePalette, isDark: Bool) {
        let colors = palette.colors(isDark: isDark)
        for (index, slice) in colors.chart.enumerated() {
            #expect(slice.contrast(with: colors.surface) >= 3, "slice \(index)")
            #expect(slice.difference(from: colors.danger) >= 20, "slice \(index) looks like money owed")
            #expect(slice.difference(from: colors.success) >= 20, "slice \(index) looks like money paid")
            for other in colors.chart[(index + 1)...] {
                #expect(slice.difference(from: other) >= 20, "slice \(index) looks like another")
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

    @Test func colorDifferenceMatchesReferenceValues() {
        #expect(abs(RGB(0x000000).difference(from: RGB(0xFFFFFF)) - 100) < 0.1)
        #expect(abs(RGB(0xFF0000).difference(from: RGB(0x00FF00)) - 170.6) < 0.5)
        #expect(RGB(0x123456).difference(from: RGB(0x123456)) == 0)
    }
}

private extension RGB {
    /// CIE76 color difference (distance in CIELAB, D65): 0 is identical, about 2 is barely noticeable.
    func difference(from other: RGB) -> Double {
        let (a, b) = (lab, other.lab)
        return ((a.0 - b.0) * (a.0 - b.0) + (a.1 - b.1) * (a.1 - b.1) + (a.2 - b.2) * (a.2 - b.2)).squareRoot()
    }

    private var lab: (Double, Double, Double) {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        func curve(_ value: Double) -> Double {
            value > 0.008856 ? cbrt(value) : 7.787 * value + 16.0 / 116
        }
        let (r, g, b) = (linear(red), linear(green), linear(blue))
        let x = curve((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047)
        let y = curve(0.2126 * r + 0.7152 * g + 0.0722 * b)
        let z = curve((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
        return (116 * y - 16, 500 * (x - y), 200 * (y - z))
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
