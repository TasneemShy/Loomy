---
name: theme-tokens
description: Rules for color and theming in Loomy - semantic tokens, light and dark variants, WCAG contrast, and how views must read colors. Use when adding or changing a theme, a palette, or any color in a view or chart.
---

# Loomy theme tokens

## Tokens (every theme defines all of them, for light and dark)

| Token | Use | Minimum contrast |
|---|---|---|
| `background` | screen background | - |
| `surface` | cards, list rows, sheets | - |
| `text` | primary text | 4.5:1 on background and on surface |
| `secondaryText` | captions, labels | 4.5:1 on background and on surface |
| `accent` | buttons, selection, chart bars | 3:1 on background and surface; text on accent 4.5:1 |
| `success` / `danger` | paid / owed, profit / debt | 3:1 on surface, always paired with text or a symbol |
| category colors | online/offline, solo/group, school/university | 3:1 on surface |

Ratios are WCAG 2.1 relative-luminance contrast. The theme contrast test in `LoomyTests` must cover every theme and both appearances; adding a theme without passing it is not allowed.

## Building a theme from `docs/design/palettes.md`

1. Pick the palette's lightest color as the light `background`, a near-neutral step for `surface`, and its darkest color (or near-black) for `text`.
2. For dark: invert the roles (darkest → background, a slightly lighter step → surface, lightest → text). Do not reuse light values unchanged.
3. Use the most saturated color as `accent`; darken or lighten it per appearance until it reaches 3:1.
4. Run the contrast test before touching any view.

## In views

- Read colors only from the theme (`Color.theme.*` today; the environment `ThemeStore` once D1 lands).
- Never `Color.red`, `.blue`, `Color(hex:)`, `Color("Name")` or `.foregroundColor(.green)` in `Loomy/Views`. The `swift-guard` hook flags these.
- System semantic styles (`.primary`, `.secondary`, `.tint`) are allowed only where the theme intentionally defers to the system.
- Charts: `.foregroundStyle` from tokens; give each series a label so meaning does not rely on color.
- Avoid asset names that clash with SwiftUI symbols (`Secondary` asset already clashes with `Color.secondary`).
