---
name: theme-tokens
description: Rules for color and theming in Loomy - semantic tokens, light and dark variants, WCAG contrast, and how views must read colors. Use when adding or changing a theme, a palette, or any color in a view or chart.
---

# Loomy theme tokens

## Where things live

- `Loomy/Theme/Theme.swift`: `RGB` (with WCAG contrast), `ThemeColors`, `ThemePalette` (the curated palettes), `Appearance` (system/light/dark), `ThemeSettings` (UserDefaults keys and the old `appTheme` migration), `ThemeTokens` (the `Color`s views use), the `\.theme` environment value, `loomyThemeRoot()` and `applyLoomyTheme()`.
- `Loomy/Theme/ThemePalette+Colors.swift`: generated hex values. Never edit by hand; run `scripts/generate-theme-palettes.py > Loomy/Theme/ThemePalette+Colors.swift`.
- `LoomyTests/ThemeTests.swift`: contrast test for every palette in both appearances, plus the settings migration.

Palette and appearance are separate settings: any palette works in light and dark.

## Tokens (every palette defines all of them, for light and dark)

| Token | Use | Minimum contrast |
|---|---|---|
| `background` | screen background | - |
| `surface` | cards, list rows, sheets | differs from background |
| `text` | primary text | 4.5:1 on background and surface |
| `secondaryText` | captions, labels, placeholders | 4.5:1 on background, surface and its own badge fill |
| `accent` | tint: buttons, toggles, selection, chart marks | 4.5:1 on background and surface (tinted buttons are text) |
| `onAccent` | text/icons on a filled accent shape | 4.5:1 on accent |
| `success` / `danger` / `info` | paid, credit / owed, destructive / neutral stats | 4.5:1 on background, surface and its own badge fill |
| `online` `inPerson` `school` `university` | categories; draw them with the badges in `SessionBadges.swift` | same as success |
| `chart` | chart slices, in order | 3:1 on surface |

Badges fill with `theme.badgeFill(color)` (the color at 15%); the generator and the test guarantee text in that color stays at 4.5:1 on it. Do not use other opacities behind colored text.

## Adding or changing a palette

1. Add the source colors to `docs/design/palettes.md`.
2. Add a row to `THEMES` in `scripts/generate-theme-palettes.py` (id, name, tint, light accent seed, dark accent seed) and a case to `ThemePalette` with its `name`.
3. Regenerate `ThemePalette+Colors.swift` and run the tests. The script prints the contrast it reached; the test is the gate.
4. If you remove a palette, map its old raw value in `ThemeSettings` so saved choices still resolve.

## In views

- Add `@Environment(\.theme) private var theme` and use `theme.surface`, `theme.danger`, etc.
- The root already sets `.tint(theme.accent)` and `.foregroundStyle(theme.text)`; do not add `.tint(.blue)`-style overrides.
- Never `Color.red`, `.blue`, `Color(hex:)`, `Color("Name")` or `.foregroundColor(.green)` in `Loomy/Views`. The `swift-guard` hook flags these.
- `UIViewRepresentable`s read `context.environment.theme` in `makeUIView` and again in `updateUIView` (see `LoomyCalendar`), or they will not follow theme changes.
- Opacity of a token for decoration (shadows, hairlines) is fine; behind text use `badgeFill`.
- Charts: `.foregroundStyle` from tokens; give each series a label so meaning does not rely on color.
