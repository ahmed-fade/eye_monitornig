# Design System — "Signal" (2026-12-15)

Visual direction: a blend of a clinical/editorial look (deep teal→indigo gradients, confident oversized headlines, data shown as gauges/sliders, generous white space) and enough warmth (a bold amber/coral accent, softer rounded cards) that it doesn't read cold. This is an EOG eye-fatigue monitoring app, so the hero graphic and data visuals are built around *signal* (an eye whose iris is a waveform), not stock eye-exam or anatomy imagery. This file is the single source of truth. Follow it exactly. The previous Posify-inspired green/teal kit is kept further down, commented out, for rollback only — do not follow it.

## 0. Information architecture notes

The router (`core/router/app_router.dart`) supports two hardware modes depending on whether `AppConfig.eogServerBaseUrl` is set:
- **Server mode** (glasses push over WiFi to `server.py`): nav is Home / Live / History / Settings. There is no Device or Monitoring tab — the whole session (baseline → record → results) happens on the Predictions page.
- **BLE mode** (direct Bluetooth, mock or real): nav is Home / Device / Monitor / Results / History / Settings.

Rule going forward: **every call-to-action must be mode-aware**. Never point a button at `AppRoutes.monitoring` or `AppRoutes.device` unless BLE mode is active (`AppConfig.eogServerBaseUrl.isEmpty`); in server mode, the equivalent action goes to `AppRoutes.serverDashboard`. This was a real bug in the old dashboard ("Start session" always opened the BLE-only Monitoring page, which isn't reachable from server mode's nav bar) and must not be reintroduced.

## 1. Color System

### 1.1 Brand accent (warm — primary actions, active icons, links)

| Token | Shade | Hex | Usage |
|-------|-------|-----|-------|
| primary-0 | Lightest peach tint | `#FFF3E8` | Tinted backgrounds, success-adjacent banners |
| primary-25 | Very light | `#FFE4CC` | Hover background for light elements |
| primary-50 | Light | `#FFCB99` | Disabled/soft accents, chips |
| primary-100 | Medium light | `#FFAD66` | Secondary highlights, illustration mid-tone |
| primary-200 | Medium | `#FF8F3D` | Button hover |
| primary-300 | Brand accent | `#E8622A` | Default buttons, active icons, links |
| pressed-primary | Pressed | `#C9501E` | Button pressed state |

### 1.2 Brand gradient (deep teal → indigo — hero banners, splash, nav bar, dark surfaces)

| Token | Shade | Hex | Usage |
|-------|-------|-----|-------|
| secondary-0 | Lightest | `#E3F2F3` | Card backgrounds, dividers |
| secondary-25 | Very light | `#C3E4E6` | Borders, input outlines |
| secondary-50 | Light | `#8FC9CD` | Placeholder text, inactive icons |
| secondary-100 | Medium | `#4FA3AA` | Secondary text on light, illustration accents |
| secondary-200 | Dark | `#1C7D85` | Secondary buttons, headings on light |
| secondary-300 | Darkest teal | `#0B2A33` | Dark surfaces, nav bar pill, hero gradient end (near) |
| hero-start | Gradient stop | `#0B1F3A` | Hero banner gradient, top-left stop |
| hero-end | Gradient stop | `#0F8B9E` | Hero banner gradient, bottom-right stop |

Hero gradient = `LinearGradient(begin: topLeft, end: bottomRight, colors: [hero-start, hero-end])`. Use it behind the eye/waveform illustration on the dashboard header, splash, and the auth brand panel — never as a full-page background (it's a banner/panel treatment, not a wallpaper).

### 1.3 Greyscale (slightly cool-tinted, not pure neutral)

| Token | Hex | Usage |
|-------|-----|-------|
| grey-0 | `#FFFFFF` | Card/surface |
| grey-50 | `#F6F8FA` | App background (light mode) |
| grey-100 | `#EDEFF2` | Section backgrounds |
| grey-200 | `#DADFE3` | Borders |
| grey-400 | `#99A1AC` | Muted text |
| grey-600 | `#56606E` | Body text (secondary) |
| grey-800 | `#202833` | Body text (primary) |
| grey-900 | `#0B1324` | Headings, dark pills |

### 1.4 Status colors (decoupled from brand accent so they never clash with it)

| Status | Background | Text |
|--------|------------|------|
| Success / Ready | `#DCFCE8` | `#16A34A` |
| Warning / In progress | `#FEF3C7` | `#CA8A04` |
| Error | `#FDE8E8` | `#DC2626` |
| Info | `#E6F0FF` | `#2563EB` |

### 1.5 Dark Mode

| Role | Hex |
|------|-----|
| Background | `#0B1220` |
| Surface / cards | `#141B2E` |
| Border | `#28334A` |
| Primary text | `#FFFFFF` |
| Secondary text | `#A8B3C4` |
| Brand accent | `#FF8F3D` (lighter than light-mode `#E8622A` for contrast on dark) |

**Rules**: Support light and dark mode from day one. Use tokens, never hard-coded hex values in components.

## 2. Typography

Headings: **Sora** (Google Fonts) — more character than a plain grotesque, reads confident/editorial at large sizes. Body/UI text: **Plus Jakarta Sans** (unchanged) for readability at small sizes.

Weights: Regular 400, Medium 500, SemiBold 600, Bold 700.

| Style | Font | Size / Line height | Weight |
|-------|------|--------------------|--------|
| Display (hero headline only) | Sora | 34 / 40 | Bold |
| Heading 1 | Sora | 28 / 36 | Bold |
| Heading 2 | Sora | 22 / 30 | SemiBold |
| Heading 3 | Sora | 19 / 27 | SemiBold |
| Body Large | Plus Jakarta Sans | 16 / 24 | Medium |
| Body | Plus Jakarta Sans | 15 / 22 | Regular |
| Caption | Plus Jakarta Sans | 13 / 18 | Regular |

Headings use grey-900 (light mode) or white (dark mode). Body text uses grey-800 / grey-600. Headers must be clearly larger than body text, but avoid oversized text centred in the middle of a screen (use Heading 2 for centred page headers).

## 3. Spacing, Radius, Borders

Unchanged from before — spacing scale (4px base): **4, 8, 12, 16, 20, 24, 32, 40, 48 px**. Default screen side paddings: 16px. Gap between cards: 12px.

### Border radius

| Element | Radius |
|---------|--------|
| Buttons, chips, search bar, tab/nav bar | Fully rounded (pill): `9999px` |
| Cards, list items | `16px` |
| Hero banner panel | `24px` |
| Images inside cards | `16px` |
| Bottom sheets / modals | `24px` top corners |

### Borders & Shadows

`1px solid secondary-25` (light) or `#28334A` (dark). Soft shadows only, e.g. `0 4px 16px rgba(0,0,0,0.06)`.

## 4. Hero illustration

Two hero treatments are in use, by design, for different screens:

### 4.1 Photo hero (dashboard) — current

The dashboard's hero is the project owner's reference eye photo (`assets/images/eye_hero.png`), shown **in full** — `AspectRatio` (matching the asset's own 860:415 ratio) + `BoxFit.contain` inside a 24px-radius (`AppRadius.hero`) rounded panel, no crop, no scrim, no blur. The asset itself already bakes in its own "Blink Rate" and "Eye Moisture" callouts (top-right / bottom-left), so cropping it (the old `BoxFit.cover` treatment) or drawing a dark scrim + white headline over it (the old overlay treatment) cut off or hid that content — never do either again. The greeting sits in a plain row above the image; the headline and status line sit in plain dark text below it. Text must never be layered on top of this image.

Above the headline sits a small pill-shaped kicker badge — `✨ LIVE SIGNAL` in `primary-0` background / `primary-300` text+icon, caption size, bold, letter-spaced — a quick shot of brand color and personality before the headline, not a static page heading. The headline itself is `AppTypography.heroTagline` (Sora, 27px, ExtraBold `w800`, tight tracking) rather than `display` — smaller than `display` (34px, reserved for a screen whose hero has no image under it, see 4.2) but upright and bold, not muted, so it still feels energetic. It's two-tone: the first line in `grey-900`/white (`onSurface`), the second line (the clause after the comma) in `primary-300`, via `Text.rich` — a warm color pop instead of a flat single-color headline. Do not make this headline italic or desaturated again; the project owner has twice asked for it to feel upbeat and eye-catching, not quiet/editorial.

The "Start session" CTA and the two stat tiles (`_HeroStatTiles`) sit further below, in the next section: CTA first, `AppSpacing.lg` of vertical margin, then the stat tiles, above the "Today" section.

**Asset provenance caveat**: `eye_hero.png` was supplied by the project owner as visual reference (it appears to be a crop from a third-party UI-kit/portfolio mockup), not drawn for this app. Fine for this academic prototype; swap it for a properly licensed or original image before any public/commercial release.

### 4.2 Vector "Signal Eye" (other screens, no photo supplied)

`shared/widgets/signal_eye.dart` — a custom-drawn (CustomPainter, no image assets) almond eye whose iris is rendered as a radial EOG waveform: concentric rings plus a live-looking trace arcing through the iris, in the hero gradient colors with a white sclera. Use this on screens where no reference photo exists (splash, auth) — it signals "this reads your signal" rather than "this is a vision test" without needing an image asset.

Variants: **Hero size** (full detail, animated trace, respects reduced-motion) and **Mark size** (same scale as `AppLogo`, simplified, static).

Both live in `shared/widgets/` alongside `app_logo.dart`. `AppLogo`'s small eye-blink mark remains the literal app icon/logo everywhere (top-left of the dashboard hero, nav, etc.) regardless of which hero treatment a screen uses.

## 5. Data display — gauges over plain rows

Per-metric data (blink rate, signal quality, fatigue level, baseline freshness, dryness/strain-equivalent readings) is shown as a labelled horizontal gauge: label + current-state word on one line (e.g. "Signal quality — Good"), a filled track below it, min/max implicit. This replaces plain icon+text rows for anything that is fundamentally a measurement. Plain label/value rows (`LabelValueRow`) remain correct for non-measurement facts (name, age, country, device ID, timestamps).

## 6. Buttons

### 6.1 Shape (the "bowl" shape)

All buttons are pill-shaped: `border-radius: 9999px`. No square or slightly rounded buttons anywhere in the app.

- **Height**: 48px (large/default), 40px (medium), 32px (small).
- **Horizontal padding**: 24px (large), 16px (medium), 12px (small).
- **Icon-only buttons**: perfect circle, 40-44px.
- **Text**: Plus Jakarta Sans SemiBold, 14-16px, centered.
- **Icon + label gap**: 8px.

### 6.2 Variants and states

#### Primary button

| State | Background | Text |
|-------|------------|------|
| Default | primary-300 `#E8622A` | White |
| Hover | primary-200 `#FF8F3D` | White |
| Pressed | pressed-primary `#C9501E` | White |
| Disabled | primary-50 `#FFCB99` | White at 70% |

#### Secondary (dark pill)

| State | Background | Text |
|-------|------------|------|
| Default | grey-900 `#0B1324` | White |
| Hover | secondary-200 `#1C7D85` | White |
| Pressed | secondary-300 `#0B2A33` | White |

#### Outline / Ghost

| State | Background | Border | Text |
|-------|------------|--------|------|
| Default | Transparent | secondary-25 | grey-900 |
| Hover | primary-0 `#FFF3E8` | primary-300 | primary-300 |
| Pressed | primary-25 | primary-300 | primary-300 |

### 6.3 Hover behavior rules

- Hover must change the background color only, never size or layout.
- Transition: `background-color 200ms ease-in-out`.
- Mobile touch has no hover; apply the pressed color during touch, default on release.

## 7. Scroll Reveal (Progressive Content Loading)

Unchanged from before: fade+slide-up on first viewport entry, 80ms stagger (max 5 per group), 400ms ease-out, once only, respects reduced motion. See `shared/widgets/scroll_reveal.dart`.

## 8. Component Notes

- **Cards**: white (grey-0) surface, 16px radius, 12-16px padding, soft border.
- **Hero banner**: full-width panel with a wave-clipped bottom edge (see 4.1) on the dashboard; a plain 24px-radius gradient panel (see 4.2) on screens without a photo asset. Display/heading-1 text in white, used once per screen, never full-bleed behind body content below the fold.
- **Stat tiles**: 1-2 compact white tiles (icon + label + bold value, soft shadow, no border) in a `Row` below the hero's "Start session" button (`AppSpacing.lg` margin between them), for a quick-glance read before the detailed gauge card below. See `_HeroStatTiles` / `_StatTile` in `dashboard_page.dart`.
- **Shortcuts rail**: a horizontal `ListView` of circular icon buttons (56px, primary-0 tint, primary-300 icon) with a caption label beneath, for frequent single-tap navigation — used in place of the old bordered-card grid, which read as flat and boxy. See `_ShortcutsRail` / `_ShortcutButton`.
- **Bottom navigation**: floating dark pill (grey-900 / secondary-300), 64px height, 16px margin from edges. Active item is a primary-300 (amber) pill with icon + label; inactive items are icon-only in grey-400.
- **Metric gauges**: see section 5; used for the detailed per-metric card below the hero, distinct from the floating stat tiles above.
- **Icons**: outline style, 24px, 1.5px stroke, color grey-800 (inactive) or primary-300 (active).

## 9. General Rules

- Use design tokens for every color, size, and radius. No magic numbers.
- Every interactive element needs default, hover/pressed, focus, and disabled states.
- Text contrast must meet WCAG AA (4.5:1 for body text).
- Minimum touch target: 44x44px.
- Keep layouts clean with generous whitespace; the brand accent is used sparingly for actions and highlights, the hero gradient only for the one banner per screen.

---

<!-- Previous design system (Posify-inspired green/teal kit) — kept for rollback only, not in effect.

# Design System

Visual direction inspired by the Posify Mobile UI Kit: a fresh green brand, soft teal-grey neutrals, rounded surfaces, and a clean sans-serif. This file is the single source of truth for colors, typography, spacing, buttons, and scroll behavior. Follow it exactly.

Note: Hex values below were extracted visually from the reference screenshots. Before final implementation, verify each value with an eyedropper on the original Figma file and update this table if any differ.

## 1. Color System

### 1.1 Primary (Green)

| Token | Shade | Hex (approx.) | Usage |
|-------|-------|---------------|-------|
| primary-0 | Lightest mint | `#EAFCF2` | Tinted backgrounds, success banners |
| primary-25 | Very light | `#D3F8E3` | Hover background for light elements |
| primary-50 | Light | `#AAF0C9` | Disabled/soft accents, chips |
| primary-100 | Medium light | `#7DE6AC` | Secondary highlights, illustrations |
| primary-200 | Medium | `#4DDB8F` | Button hover |
| primary-300 | Brand green | `#22C55E` | Default buttons, logo, active icons, links |

### 1.2 Secondary (Teal-Grey)

| Token | Shade | Hex (approx.) | Usage |
|-------|-------|---------------|-------|
| secondary-0 | Lightest | `#E4EEEC` | Card backgrounds, dividers |
| secondary-25 | Very light | `#CCDAD7` | Borders, input outlines |
| secondary-50 | Light | `#9DB3AF` | Placeholder text, inactive icons |
| secondary-100 | Medium | `#6C8A86` | Secondary text |
| secondary-200 | Dark | `#386360` | Secondary buttons, headings on light |
| secondary-300 | Darkest teal | `#052F2C` | Dark surfaces, nav bar accents |

### 1.3 Greyscale

| Token | Hex | Usage |
|-------|-----|-------|
| grey-0 | `#FFFFFF` | Card/surface |
| grey-50 | `#F7F8F8` | App background (light mode) |
| grey-100 | `#EDEEEE` | Section backgrounds |
| grey-200 | `#D9DBDB` | Borders |
| grey-400 | `#9A9E9E` | Muted text |
| grey-600 | `#5A5E5E` | Body text (secondary) |
| grey-800 | `#222424` | Body text (primary) |
| grey-900 | `#111111` | Headings, dark pills |

### 1.4 Status Colors

| Status | Background | Text |
|--------|------------|------|
| Success / Ready | `#EAFCF2` | `#22C55E` |
| Warning / In progress | `#FFF4D6` | `#D99A00` |
| Error | `#FDE8E8` | `#DC2626` |
| Info | `#E6F0FF` | `#2563EB` |

### 1.5 Dark Mode

| Role | Hex |
|------|-----|
| Background | `#171717` |
| Surface / cards | `#232525` |
| Border | `#343737` |
| Primary text | `#FFFFFF` |
| Secondary text | `#A8ADAD` |
| Brand green | `#22C55E` (unchanged) |

**Rules**: Support light and dark mode from day one. Use tokens, never hard-coded hex values in components.

## 2. Typography

Font family: **Plus Jakarta Sans** (Google Fonts). Fallback: `system-ui, sans-serif`.

Weights: Regular 400, Medium 500, SemiBold 600, Bold 700.

| Style | Size / Line height | Weight |
|-------|-------------------|--------|
| Heading 1 | 28 / 36 | Bold |
| Heading 2 | 22 / 30 | SemiBold |
| Heading 3 | 19 / 27 | SemiBold |
| Body Large | 16 / 24 | Medium |
| Body | 15 / 22 | Regular |
| Caption | 13 / 18 | Regular |

Headings use grey-900 (light mode) or white (dark mode). Body text uses grey-800 / grey-600.

Headers must be clearly larger than body text, but avoid oversized text centred in the middle of a screen (use Heading 2 for centred page headers).

## 3. Spacing, Radius, Borders

Spacing scale (4px base): **4, 8, 12, 16, 20, 24, 32, 40, 48 px**. Use only these values for padding, margin, and gaps. Default screen side paddings: 16px. Gap between cards: 12px.

### Border radius

| Element | Radius |
|---------|--------|
| Buttons, chips, search bar, tab/nav bar | Fully rounded (pill): `9999px` |
| Cards, list items | `16px` |
| Images inside cards | `16px` |
| Bottom sheets / modals | `24px` top corners |

### Borders

`1px solid secondary-25` (light) or `#343737` (dark). Prefer soft borders over heavy shadows.

### Shadows

Very soft only, e.g. `0 4px 16px rgba(0,0,0,0.06)`.

## 4. Buttons

### 4.1 Shape (the "bowl" shape)

All buttons are pill-shaped: `border-radius: 9999px` (fully rounded ends, like a bowl/capsule). No square or slightly rounded buttons anywhere in the app.

- **Height**: 48px (large/default), 40px (medium), 32px (small).
- **Horizontal padding**: 24px (large), 16px (medium), 12px (small).
- **Icon-only buttons** (e.g. the green "+" add button, cart, notifications): perfect circle, 40-44px.
- **Text**: Plus Jakarta Sans SemiBold, 14-16px, centered.
- **Icon + label gap**: 8px.

### 4.2 Variants and states

#### Primary button

| State | Background | Text |
|-------|------------|------|
| Default | primary-300 `#22C55E` | White |
| Hover | primary-200 `#4DDB8F` | White (or grey-900 if contrast is too low) |
| Pressed | `#1AA64D` (darker green) | White |
| Disabled | primary-50 `#AAF0C9` | White at 70% |

#### Secondary (dark pill)

| State | Background | Text |
|-------|------------|------|
| Default | grey-900 `#111111` | White |
| Hover | secondary-200 `#386360` | White |
| Pressed | secondary-300 `#052F2C` | White |

#### Outline / Ghost

| State | Background | Border | Text |
|-------|------------|--------|------|
| Default | Transparent | secondary-25 | grey-900 |
| Hover | primary-0 `#EAFCF2` | primary-300 | primary-300 |
| Pressed | primary-25 | primary-300 | primary-300 |

#### Category chips (Hot Drink, Food, etc.)

- Pill shape, 36px height.
- Unselected: white background, grey-200 border, grey-800 text. Hover: primary-0 background.
- Selected: grey-900 background, white text.

### 4.3 Hover behavior rules

- Hover must change the background color (see tables above). It must never change size or layout.
- Transition: `background-color 200ms ease-in-out` (also for border and text color).
- Mobile touch has no hover. On touch screens, apply the same "hover" color as the pressed state during touch, and return to default on release.
- Hover and pressed states apply to web, tablet, and mouse/stylus users.

## 5. Scroll Reveal (Progressive Content Loading)

Content must not appear all at once. As the user scrolls down, sections and items appear piece by piece.

### 5.1 Behavior

- Each card, list item, and section is hidden initially (opacity 0, shifted down 24px).
- When an element enters the viewport (about 15% visible), it fades in and slides up into place.
- Items within the same group appear with a stagger of 80ms between each (max 5 items staggered per group, then the rest appear together).
- Animation: duration 400ms, easing ease-out.
- Each element animates once only. It stays visible when scrolling back up.
- Above-the-fold content (first screen) animates in on load with the same stagger.
- Respect reduced-motion accessibility settings: if the user has reduced motion enabled, show content instantly without animation.

### 5.2 Data loading (lists)

- Use pagination / lazy loading: load the first 10 items, then load the next 10 when the user is near the bottom (about 200px from end).
- While loading the next batch, show skeleton placeholders (grey rounded rectangles, grey-100, with a subtle shimmer). Skeletons use the same 16px radius as real cards.
- Never block the whole screen with a single spinner for list content.

### 5.3 Implementation reference (Flutter)

Use `VisibilityDetector` (or a `ListView.builder`) with `AnimatedOpacity` + `AnimatedSlide` (400ms, `Curves.easeOut`) per item, triggered once on first visibility. Use `ListView.builder` with `initialChildCount` and pagination triggers.

## 6. Component Notes

- **Search bar**: pill shape, 48px height, grey-50 background, grey-200 border, search icon on left, placeholder in secondary-50.
- **Cards**: white (grey-0) surface, 16px radius, 12-16px padding, soft border or very light shadow.
- **Bottom navigation**: floating dark pill (grey-900), 64px height, 16px margin from screen edges. Active item is a green (primary-300) pill with icon + label; inactive items are icon-only in grey-400.
- **Order status tags**: small pill, status background + status text color from section 1.4.
- **Icons**: outline style, 24px, 1.5px stroke, color grey-800 (inactive) or primary-300 (active).
- **Header**: logo left, circular icon buttons (cart, notifications) right. Notification badge is a small red dot.

## 7. General Rules

- Use design tokens for every color, size, and radius. No magic numbers.
- Every interactive element needs default, hover/pressed, focus, and disabled states.
- Text contrast must meet WCAG AA (4.5:1 for body text). White on `#22C55E` is borderline for small text, so use SemiBold/Bold at 14px or larger.
- Minimum touch target: 44x44px.
- Keep layouts clean with generous whitespace; the green brand color is used sparingly for actions and highlights.

-->

