//
//  Theme.swift
//  Loomy
//
//  The app's color system. Views read colors only from `@Environment(\.theme)`;
//  the palette and appearance the user picks in Settings decide what they resolve to.
//

import SwiftUI

// MARK: - Raw values

/// An sRGB color as plain numbers, so palettes can be checked for contrast without SwiftUI.
nonisolated struct RGB: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    /// This color with `other` laid over it at `opacity`.
    func overlaid(with other: RGB, opacity: Double) -> RGB {
        RGB(red: red + (other.red - red) * opacity,
            green: green + (other.green - green) * opacity,
            blue: blue + (other.blue - blue) * opacity)
    }

    /// WCAG 2.1 relative luminance.
    var luminance: Double {
        func channel(_ value: Double) -> Double {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }

    /// WCAG 2.1 contrast ratio, from 1 to 21.
    func contrast(with other: RGB) -> Double {
        let (lighter, darker) = luminance > other.luminance ? (luminance, other.luminance) : (other.luminance, luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

/// Every token of one palette in one appearance.
nonisolated struct ThemeColors: Hashable, Sendable {
    /// Badges fill with their own color at most this opaque; status and category colors stay readable on it.
    static let badgeFillOpacity = 0.15

    /// Screen background behind lists and cards.
    var background: RGB
    /// Cards, list rows and other raised content.
    var surface: RGB
    var text: RGB
    var secondaryText: RGB
    /// Tint for buttons, toggles, icons and charts.
    var accent: RGB
    /// Text and icons drawn on a filled accent shape.
    var onAccent: RGB
    /// Money received, paid in full, credit.
    var success: RGB
    /// Money owed, destructive actions, errors.
    var danger: RGB
    /// Neutral highlights (counts, informational stats).
    var info: RGB
    var online: RGB
    var inPerson: RGB
    var school: RGB
    var university: RGB
}

// MARK: - Increase Contrast

extension ThemeColors {
    /// The contrast every text token reaches when iOS "Increase Contrast" is on (WCAG AAA).
    static let increasedContrastRatio = 7.0

    /// This palette for iOS "Increase Contrast": each text-capable token is moved toward black
    /// (light) or white (dark) just far enough to reach 7:1 on the background, on cards and on
    /// its own badge fill. Backgrounds stay as they are, so the palette still looks like itself.
    func increasedContrast() -> ThemeColors {
        let isDark = background.luminance < text.luminance
        let extreme = isDark ? RGB(0xFFFFFF) : RGB(0x000000)
        let ratio = Self.increasedContrastRatio

        func strengthened(_ token: RGB, onBadge: Bool) -> RGB {
            var amount = 0.0
            while amount < 1 {
                let candidate = token.overlaid(with: extreme, opacity: amount)
                let badge = surface.overlaid(with: candidate, opacity: Self.badgeFillOpacity)
                if candidate.contrast(with: background) >= ratio,
                   candidate.contrast(with: surface) >= ratio,
                   !onBadge || candidate.contrast(with: badge) >= ratio {
                    return candidate
                }
                amount += 0.02
            }
            return extreme
        }

        var result = self
        result.text = strengthened(text, onBadge: false)
        result.secondaryText = strengthened(secondaryText, onBadge: true)
        result.accent = strengthened(accent, onBadge: false)
        // onAccent is white on light palettes and black on dark ones, so a stronger accent only helps it.
        result.success = strengthened(success, onBadge: true)
        result.danger = strengthened(danger, onBadge: true)
        result.info = strengthened(info, onBadge: true)
        result.online = strengthened(online, onBadge: true)
        result.inPerson = strengthened(inPerson, onBadge: true)
        result.school = strengthened(school, onBadge: true)
        result.university = strengthened(university, onBadge: true)
        return result
    }
}

extension ThemeColors {
    /// The track of a switch that is on: the accent, darkened where the white knob would be lost on it
    /// (the pale dark-mode accents). 3:1 is the WCAG minimum for controls.
    nonisolated var switchTrack: RGB {
        let knob = RGB(0xFFFFFF)
        var shade = 0.0
        var track = accent
        while track.contrast(with: knob) < 3, shade < 1 {
            shade += 0.02
            track = accent.overlaid(with: RGB(0x000000), opacity: shade)
        }
        return track
    }
}

// MARK: - User choices

/// The curated color palettes. Values live in ThemePalette+Colors.swift.
nonisolated enum ThemePalette: String, CaseIterable, Identifiable, Sendable {
    case loomy, oceanic, berry, earth, naval, misty

    static let `default` = ThemePalette.loomy

    var id: String { rawValue }

    var name: LocalizedStringKey {
        switch self {
        case .loomy: "Loomy"
        case .oceanic: "Oceanic"
        case .berry: "Berry"
        case .earth: "Earth"
        case .naval: "Naval"
        case .misty: "Misty"
        }
    }
}

/// Light, dark, or follow the system. Independent of the palette.
nonisolated enum Appearance: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark

    var id: String { rawValue }

    var name: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// UserDefaults keys and the one-time move from the old single "appTheme" setting.
nonisolated enum ThemeSettings {
    static let paletteKey = "themePalette"
    static let appearanceKey = "appearance"
    static let legacyKey = "appTheme"

    /// Splits the pre-T4 "appTheme" value into a palette and an appearance, once.
    /// Old themes that no longer exist fall back to Loomy, keeping dark mode for the ones that forced it.
    static func migrateLegacyTheme(in defaults: UserDefaults) {
        guard let legacy = defaults.string(forKey: legacyKey) else { return }
        defer { defaults.removeObject(forKey: legacyKey) }
        // Never overwrite a choice made with the new settings.
        guard defaults.string(forKey: paletteKey) == nil, defaults.string(forKey: appearanceKey) == nil else { return }

        let (palette, appearance) = mapping(forLegacy: legacy)
        defaults.set(palette.rawValue, forKey: paletteKey)
        defaults.set(appearance.rawValue, forKey: appearanceKey)
    }

    static func mapping(forLegacy legacy: String) -> (ThemePalette, Appearance) {
        switch legacy {
        case "Light": (.default, .light)
        case "Dark": (.default, .dark)
        case "Oceanic": (.oceanic, .light)
        case "Misty": (.misty, .light)
        case "Naval": (.naval, .light)
        case "Berry": (.berry, .dark)
        case "Earth": (.earth, .dark)
        case "Sunset", "Slate", "Noir": (.default, .dark)
        case "Nature", "Creamy", "Frost", "Spring", "Midnight": (.default, .light)
        default: (.default, .system)
        }
    }
}

// MARK: - What views read

/// The resolved colors views draw with. Read it with `@Environment(\.theme) private var theme`.
struct ThemeTokens {
    let background, surface, text, secondaryText, accent, onAccent: Color
    let success, danger, info: Color
    let online, inPerson, school, university: Color
    let switchTrack: Color

    init(_ colors: ThemeColors) {
        background = colors.background.color
        surface = colors.surface.color
        text = colors.text.color
        secondaryText = colors.secondaryText.color
        accent = colors.accent.color
        onAccent = colors.onAccent.color
        success = colors.success.color
        danger = colors.danger.color
        info = colors.info.color
        online = colors.online.color
        inPerson = colors.inPerson.color
        school = colors.school.color
        university = colors.university.color
        switchTrack = colors.switchTrack.color
    }

    init(palette: ThemePalette, colorScheme: ColorScheme, increasedContrast: Bool = false) {
        let colors = palette.colors(isDark: colorScheme == .dark)
        self.init(increasedContrast ? colors.increasedContrast() : colors)
    }

    /// Fill for a badge whose text or icon is drawn in `color` on a surface.
    func badgeFill(_ color: Color) -> Color {
        color.opacity(ThemeColors.badgeFillOpacity)
    }
}

extension EnvironmentValues {
    @Entry var theme = ThemeTokens(palette: .default, colorScheme: .light)
}

// MARK: - Applying it

/// Applied once at the root: picks the appearance, resolves the palette for it and hands it down.
private struct LoomyThemeRoot: ViewModifier {
    @AppStorage(ThemeSettings.paletteKey) private var palette = ThemePalette.default
    @AppStorage(ThemeSettings.appearanceKey) private var appearance = Appearance.system

    func body(content: Content) -> some View {
        ResolvedTheme(palette: palette) { content }
            .preferredColorScheme(appearance.colorScheme)
    }
}

/// Reads the color scheme below `preferredColorScheme`, so it already reflects the user's choice.
private struct ResolvedTheme<Content: View>: View {
    let palette: ThemePalette
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let theme = ThemeTokens(palette: palette, colorScheme: colorScheme, increasedContrast: contrast == .increased)
        content
            .environment(\.theme, theme)
            .tint(theme.accent)
            .toggleStyle(SwitchToggleStyle(tint: theme.switchTrack))
            .foregroundStyle(theme.text)
    }
}

/// Screen-level styling for lists and forms: themed background behind the rows.
/// Row color is per row: give each Section `.listRowBackground(theme.surface)`.
private struct LoomyScreenModifier: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(theme.background)
    }
}

extension View {
    /// Use once, on the app's root view.
    func loomyThemeRoot() -> some View {
        modifier(LoomyThemeRoot())
    }

    /// Use on each screen's List or Form.
    func applyLoomyTheme() -> some View {
        modifier(LoomyScreenModifier())
    }
}
