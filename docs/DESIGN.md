# SomaFuse Design

SomaFuse is a planned personal scale companion for iOS 26+, built with SwiftUI. The interface supports English and Spanish, with localized labels, dates, units, and accessible descriptions.

## Navigation

- **Today** presents the latest measurement, change over time, and a concise daily summary.
- **Trends** shows selectable date ranges and clearly labeled charts.
- **Lab** groups detailed measurement exploration and comparisons.
- **Profile** contains personal settings, units, language, and accessibility preferences where applicable.

## Visual language

Use neutral surfaces, generous spacing, and clear typographic hierarchy. SF Pro serves interface text and headings. Use the system monospaced design for aligned measurements and numerical comparisons. Respect Dynamic Type, including larger accessibility sizes.

Use native Liquid Glass controls for navigation and interactive controls only. Keep charts, measurement cards, and reading surfaces neutral. Support light and dark appearances with adaptive semantic colors.

| Semantic category | Dark | Light |
| --- | --- | --- |
| Body | #72D4AD | #206D54 |
| Activity | #FF9B63 | #A34214 |
| Sleep | #A9A1F6 | #5A4DB5 |
| Heart | #FA8196 | #AD3052 |
| Respiration | #67CFE4 | #116B7B |
| Temperature | #E9C477 | #89600E |

Use these colors as category accents. Pair color with text, symbols, or line styles so meaning remains clear without color perception. Verify contrast against actual backgrounds in both appearances.

## Interaction and accessibility

Favor native SwiftUI controls and predictable navigation. Provide VoiceOver labels for measurements and charts, meaningful reading order, sufficient touch targets, and alternatives to gesture-only actions. Respect Reduce Motion and system accessibility settings. Format values using the selected locale and units.

## Design references

- [Impeccable](https://impeccable.style)
- [AI for UI skills](https://aiforui.dev/skills)
- [Meng To skills](https://github.com/MengTo/skills)
