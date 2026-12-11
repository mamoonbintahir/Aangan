# Aangan — Design System

**Principle:** simple UI, powerful features. One primary action per screen, short labels, big touch targets, animal imagery over text.

## Colour

| Token | Hex | Use |
|---|---|---|
| forest | #245C48 | Primary actions, active nav, links |
| forestDark | #1A4536 | Pressed states, headings on sage |
| sage | #DDE9D8 | Selected chips, nav indicator, soft cards |
| cream | #F5F0E6 | App background |
| mutedBlue | #D9E7E8 | Info / weather / AI accents |
| charcoal | #333C39 | Body text |
| textMuted | #5F6865 | Secondary text (≥ 4.5:1 on cream) |
| warning / warningBg | #9A6200 / #FFF1D6 | Safety notices, vet warnings |
| error | #B3261E | Errors (always paired with icon + text) |

## Type & spacing

- System font (Roboto / Android Urdu Naskh) in Phase 2; Noto Nastaliq Urdu bundled before release.
- Scale: 24 title · 18 section · 16 body · 14 secondary · 12 caption. Weights 400/600/700.
- Spacing 4 · 8 · 12 · 16 · 24 · 32. Radius 10 · 16 · 22. Cards: white, radius 16, 1 px border #E4DED2, very soft shadow.

## Components (`mobile/lib/core/widgets/`)

| Component | Notes |
|---|---|
| `AppButton` | primary / secondary / text; full width by default; built-in loading state; min height 52 |
| `AppCard` | rounded white card, optional tap |
| `AppTextField` | label above field, l10n validator keys, helper text |
| `SelectTile` | large selectable tile with emoji/icon (category, interest, language) |
| `AnimalAvatar` | photo or emoji placeholder on tinted background |
| `LoadingView` / `EmptyView` / `ErrorView` | standard states with retry |
| `SectionHeader` | title + optional "See all" |
| `CityPicker` | searchable bottom sheet of Pakistani cities |
| `NoticeBanner` | info / warning banner (seller-provided info, AI disclaimer, demo mode) |
| `showConfirmDialog` | destructive confirmations |

## RTL

All paddings use `EdgeInsetsDirectional` / symmetric values; directional icons (`arrow_forward`, chevrons) flip automatically via `Directionality`.
