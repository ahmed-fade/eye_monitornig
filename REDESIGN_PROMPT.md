# Task: Senior-level UI redesign + responsive fixes + two auth rules for `eye_monitornig`

You are a senior Flutter UI/UX engineer. Work in the Flutter project at `eye_monitornig/` (Android-first). Your job has two parts:

- **Part A:** Make every screen polished, modern, and fully responsive. Only the presentation layer changes.
- **Part B:** Add two authentication rules: email verification is required, and duplicate sign-ups are rejected. This is the **only** place where logic may change.

An audit has already been done. Its findings are below. Use them, and verify them against the code before you change anything.

---

## 0. Project context

- App: "Eye Monitoring". It monitors eye activity (EOG) and fatigue.
- These integrations must keep working exactly as they do now:
  - Firebase Authentication (email/password) and Cloud Firestore
  - A Python FastAPI AI backend (`ai_backend/`), called from `lib/services/ai_api/`
  - ESP32 + EOG sensor + light sensor over BLE (`lib/services/ble/`)
- State management: `provider` (ChangeNotifier). Routing: `go_router` (`lib/core/router/`).
- Read `eye_monitornig/design.md` first. It is the source of truth for colors, typography, spacing, buttons, and scroll-reveal behavior.

---

## 1. HARD RULES

1. **Keep the existing color palette exactly.** It already exists in `lib/core/theme/app_colors.dart`, and it matches `design.md`:
   - Primary green: `#22C55E`. Shades: `#EAFCF2`, `#D3F8E3`, `#AAF0C9`, `#7DE6AC`, `#4DDB8F`. Pressed: `#1AA64D`.
   - Secondary teal-grey: `#E4EEEC`, `#CCDAD7`, `#9DB3AF`, `#6C8A86`, `#386360`, `#052F2C`.
   - Greys: `#FFFFFF`, `#F7F8F8`, `#EDEEEE`, `#D9DBDB`, `#9A9E9E`, `#5A5E5E`, `#222424`, `#111111`.
   - Status colors: success `#EAFCF2`/`#22C55E`, warning `#FFF4D6`/`#D99A00`, error `#FDE8E8`/`#DC2626`, info `#E6F0FF`/`#2563EB`.
   - Dark mode: background `#171717`, surface `#232525`, border `#343737`, text `#FFFFFF`/`#A8ADAD`.

   Do not invent new colors. Lighter or darker shades of these colors are allowed only for states and surfaces. Use tokens and never hard-code hex values in widgets.

2. **Do not change integration or business logic**, except for the Part B scope defined in section 4. Do not modify:
   - Firestore reads/writes, collection names, document shapes
   - API/HTTP calls, URLs, request/response models (`services/ai_api/`, `prediction_repository.dart`)
   - BLE logic and sensor data handling (`services/ble/`, `ble_provider.dart`, `monitoring_provider.dart`, `signal_buffer.dart`)
   - Providers, controllers, services, models: `session_provider`, `prediction_provider`, `session_repository`, `user_preferences`, `models/`, `domain/`
   - Existing route paths and navigation behavior
   - `firebase_options.dart`, `google-services.json`, Firestore rules files, and `pubspec.yaml` dependencies

3. Some UI files also contain logic. In those files, keep every function call, callback, listener, controller, validator, and variable exactly as it is, and only restructure the widgets around them. The files are:
   - `auth_page.dart`: `_submit`, `_handleLogin`, `_handleRegister`, `_handlePasswordReset`, validators, controllers
   - `profile_setup_page.dart`: `_handleSave`, validators, the country list
   - `settings_page.dart`: `_loadPreferences`, `_setNotifications`, `_setHighContrastCharts`, `_showLogoutDialog`, `_confirmDeleteData`, `_deleteUserData`
   - `history_page.dart`, `session_detail_page.dart`: `_load`, `_refresh`, the `FutureBuilder` futures
   - `app_router.dart` → `MainNavigationShell`: `_calculateSelectedIndex` and `_onItemTapped` mapping, `context.go(...)` calls, and the `_globalRedirect` logic

   If you accidentally change any of this, restore it exactly.

4. **No new packages** unless you ask first and explain why. Everything below can be done with Flutter SDK widgets plus the packages already in `pubspec.yaml` (`fl_chart`, `google_fonts`, `provider`, `go_router`, ...).

5. Do not delete any screen or feature. `home_page.dart` is not referenced by the router. Restyle it but leave it unused.

6. **Keep existing user-visible strings** (button labels, titles, messages, including the Arabic helper texts on the prediction page) unless a change is required. The widget tests in `test/` find widgets by text. If you must change a string, update the matching test and say so.

---

## 2. Audit findings (verify, then fix)

### 2.1 Root cause of "text breaks one letter per line"

Many screens use the pattern `Row([Expanded(Text(...)), <fixed-width widget>])`. The fixed-width widget is a `StatusBadge`, an `ElevatedButton`, or a `SizedBox(width: 120/130)` label column. On a 360px screen, or at text scale 1.3–2.0, the fixed widget takes most of the row. The `Expanded` text is left with about 10–30px and wraps one character per line. Some `Row`s also contain a `Text` with no `Expanded`/`Flexible`, so they overflow.

**Fix the pattern everywhere, not only on one screen.** Use these shared widgets (section 3.3):
- `AdaptiveHeaderRow`: text and trailing widget side by side when there is room. When the space left for the text drops below a threshold (about 140 logical px, measured with `LayoutBuilder`), it stacks them vertically with the trailing widget below.
- `LabelValueRow`: label and value side by side when wide, and label above value when narrow. Never use a fixed-width label column.

### 2.2 Theme bug that kills visual hierarchy

`app_theme.dart` builds a `ColorScheme` without `onSurfaceVariant`. Flutter then defaults it to `onSurface`, so every "secondary" text in the app renders in the same color as primary text. Set:
- `onSurfaceVariant` to `secondaryText` (`#5A5E5E` light, `#A8ADAD` dark)
- `surfaceContainerHighest` and related surface-container roles to palette greys, so M3 widgets don't produce off-palette tints

Also note that `iconButtonTheme` uses a fixed `grey800` foreground, which is invisible in dark mode. Make it brightness-aware.

### 2.3 Dark-mode bugs

Several widgets hard-code light backgrounds (`AppColors.grey50`, `AppColors.grey200` borders) while their text uses `colorScheme.onSurface`. In dark mode that gives white text on a near-white background. Replace them with theme-aware surface tokens:
- `monitoring_page.dart`: `_MissingDataPlaceholder`, `_InfoChip`, chart grid/border colors
- `prediction_page.dart`: `_ServerMetric`, `_EmptyResultCard`, `_InfoPill`, chart border
- `session_detail_page.dart`: `_PredictionTile`, chart axis label `TextStyle(fontSize: 10)` (use typography tokens)
- `device_page.dart`: `_BleHelpCard` (body text hard-coded `grey800`)
- `settings_page.dart`: `_SectionHeader` (hard-coded `grey600`)

### 2.4 Per-screen findings

| Screen | File | Problems to fix |
|---|---|---|
| Splash | `features/authentication/presentation/splash_page.dart` | No logo (generic `Icons.remove_red_eye`). No `SafeArea`. Use the new `AppLogo` with a subtle entrance animation that respects reduced motion. |
| Login/Signup | `features/authentication/presentation/auth_page.dart` | No logo. Submit button is a fixed `SizedBox(height: 52)` (use theme minimum size). In landscape the form isn't vertically centered: use `LayoutBuilder` + `ConstrainedBox(minHeight: constraints.maxHeight)` inside the scroll view. On expanded widths, consider a two-pane layout (brand panel left, form right). Add a password visibility toggle (UI-only state). |
| Profile setup | `features/authentication/presentation/profile_setup_page.dart` | `_buildBrandHeader` `Row` has an unwrapped `Text`, so it overflows with large text. The long medical-conditions `labelText` gets truncated. Move the question into the field's helper/label area above the field. Fixed 52px button height. |
| Dashboard | `features/dashboard/presentation/dashboard_page.dart` | Quick-action cards are forced to `(maxWidth - 12) / 2`, so they get very narrow at 360px / 2.0x. Use a responsive grid: 1 column under about 340px of content width, 2 columns on phones, 4 on medium/expanded. It's a single column even on tablets: use a two-column layout (overview + actions | profile) on expanded. The header uses an icon placeholder: use `AppLogo`. The device status card is static text. Optionally read `BleProvider` with `context.watch` to show real connected/disconnected state, read-only and without calling any BLE methods. |
| Device | `features/device/presentation/device_page.dart` | **Letter stacking** in `_ConnectionStatusCard` (44px icon + `Expanded` text + `StatusBadge`) and `_DeviceTile` (40px icon + `Expanded` text + Connect button). The `_BleHelpCard` "Connection tips" `Row` has an unwrapped `Text`. Long device IDs need `maxLines`/ellipsis or a selectable wrap. On narrow widths the Connect button should drop below the text, full width. The Disconnect/Reconnect `Row` should stack vertically when narrow. |
| Monitoring | `features/monitoring/presentation/monitoring_page.dart` | **Letter stacking** in `_StatusRow`, `_SessionCard` header, `_QualityCard` header, and `_WaveformCard` header (`Expanded` text + badge/Hz label). The chart is a fixed `SizedBox(height: 220)`, too tall in landscape. Derive it from available height (for example, clamp between 160 and 320 based on `MediaQuery.sizeOf`). `_MetricsRow` is two `Expanded` cards with no narrow fallback: use a responsive grid. `_NotConnectedState` is not scrollable, so it overflows in landscape at 2.0x. On medium/expanded, use two columns (waveform + session | metrics + quality). |
| Results / Server dashboard | `features/predictions/presentation/prediction_page.dart` | `_ResultRow` uses a fixed `SizedBox(width: 120)` label: use `LabelValueRow`. The `_ServerDashboardCard` header `Row` ("Live server data" + "updates every 5 s") has an unflexible trailing text. The recording `Row` (REC text + Stop button) breaks when narrow. The chart is a fixed 180px high. The `DataTable` already scrolls horizontally, so keep that, but style it with theme tokens. `_ResultCard` header is text + badge. On expanded widths, use two columns. |
| History | `features/history/presentation/history_page.dart` | **Letter stacking** in `_SessionCard` (date + badge). Cards stretch edge to edge on tablets: use a max-width list or a 2-column grid on medium+. The empty state uses a fixed `SizedBox(height: 120)` spacer: center it properly in a scrollable `LayoutBuilder`. Loading uses a single spinner: per `design.md` §5.2, use the existing `shared/widgets/skeleton.dart` placeholders instead. |
| Session detail | `features/history/presentation/session_detail_page.dart` | `_Row` uses a fixed `SizedBox(width: 130)` label: use `LabelValueRow`. Text + badge headers in `_SessionMetaCard` and `_PredictionTile`. Chart fixed at 200px. Long session IDs need to wrap or be selectable. Two-column layout on expanded. |
| Settings | `features/settings/presentation/settings_page.dart` | No max width on tablets. Settings tiles should keep `maxLines` sensible at 2.0x and never clip. Group tiles into card sections with dividers (iOS/Material settings style) instead of separate bordered tiles. |
| Account info / Privacy / Device help | `features/settings/presentation/account_info_page.dart`, `privacy_page.dart`, `device_help_page.dart` | No max width. `device_help_page` uses `heading2`/`heading3` for step titles, which get huge at 2.0x: use one step down. Constrain to a readable width (about 720px). |
| Bottom nav | `shared/widgets/app_bottom_nav_bar.dart` + `MainNavigationShell` in `core/router/app_router.dart` | Six destinations in a floating 64px pill plus a 16px margin take too much height in phone landscape. Keep the pill for compact portrait. Use a `NavigationRail` (same destinations, same `onDestinationSelected` callback, same index mapping) for landscape and medium/expanded widths. The active label must not wrap at 2.0x (icon-only fallback already exists, so keep it). |
| Error/loading widgets | `shared/widgets/error_message.dart`, `loading_indicator.dart`, `offline_banner.dart` | `ErrorMessage` retry label hard-codes `TextStyle(color:)`, which loses font. Make sure all of them use typography tokens and are theme-aware. |

### 2.5 Cross-cutting issues
- The same card `BoxDecoration` is copy-pasted about 25 times. Replace it with one `AppCard` widget.
- On tablets content stretches full width. Every page needs a centered, max-width body.
- `shared/utils/responsive_layout.dart` uses breakpoints 600/900/1200. Add the new breakpoints below **without breaking the existing API** (`ResponsiveLayout`, `ResponsiveBuilder`, `AdaptiveContainer`, `ResponsiveGrid` may be used by tests).
- `StatusBadge` uses the deprecated `withOpacity`. Switch to `withValues(alpha:)`. Its `Text` should have `maxLines: 1` + ellipsis and `softWrap: false`.

---

## 3. Part A: Work process

### Step 1: Shared design system

Extend what exists. Don't rewrite it.

1. `core/theme/app_theme.dart`: fix `ColorScheme` (2.2). Add component themes for `NavigationRail`, `ListTile`, `Dialog`, `DataTable`, `SegmentedButton`/chips as needed, all from tokens. Keep `AppSpacing`, `AppRadius`, and `AppShadows`. Add `AppSizes` for icon sizes, avatar sizes, min touch target (48), and content max widths (form 480, reading 720, page 1200).
2. `shared/utils/responsive_layout.dart`: add
   - `enum WindowClass { compact, medium, expanded }` with compact < 600, medium 600–1024, expanded > 1024
   - `context.windowClass`, `context.isLandscape`, `context.pagePadding` (16 / 24 / 32), `context.gridColumns(...)`
   - Keep all existing classes working.
3. New `shared/widgets/` files:
   - `app_card.dart`: `AppCard` (surface, 16px radius, border, soft shadow optional, optional `onTap` with ink + hover per design.md §4.3)
   - `page_body.dart`: `PageBody` (SafeArea + centered `ConstrainedBox(maxWidth)` + adaptive padding + scrollable)
   - `adaptive_header_row.dart`: `AdaptiveHeaderRow` (see 2.1)
   - `label_value_row.dart`: `LabelValueRow` (see 2.1)
   - `section_header.dart`: `SectionHeader` (title + optional action)
   - `empty_state.dart`: `EmptyState` (icon, title, message, optional action, scroll-safe)
   - `responsive_grid.dart` (or extend the existing one): a `Wrap`/`LayoutBuilder` grid that computes item width from columns. **Never use `GridView` with a fixed `childAspectRatio` for cards containing text**, because it clips text at large text scales.

### Step 2: Logo (show it before using it everywhere)

Create `shared/widgets/app_logo.dart` with an `AppLogo` widget:
- Concept: a stylized eye (almond outline) whose pupil contains a small EOG waveform/pulse line. It sits inside a rounded-square "squircle" badge.
- Built with `CustomPainter` only. No image files, no new packages. Colors from the palette only: badge `primary300` with a `primary200` gradient, white eye, `secondary300` waveform.
- Variants: `AppLogo.mark(size)` (icon only) and `AppLogo.full(size)` (mark + "Eye Monitoring" wordmark in Manrope Bold). The wordmark must wrap or scale safely and never overflow.
- Add `semanticsLabel: 'Eye Monitoring logo'`.
- Before using it on all screens, render it in a simple preview (a widget test golden or a temporary debug screen) and **show me** a description or screenshot. Wait for approval.
- Then use it on: splash (large, animated in), auth (above the form, or in the brand panel on wide screens), profile setup header, dashboard header.

### Step 3: Screens, one by one

Order: splash → auth → verify-email (new, Part B) → profile setup → dashboard → device → monitoring → results → history → session detail → settings → account info → privacy → device help → navigation shell.

Apply these rules on every screen:
- No hard-coded layout widths/heights. Use `LayoutBuilder`, `MediaQuery.sizeOf`, `Expanded`, `Flexible`, `Wrap`, `AspectRatio`, `ConstrainedBox`. Fixed sizes are fine only for icons, avatars, and dividers.
- Every page body goes through `PageBody` (SafeArea + scroll + max width). Lists stay as `ListView`/`ListView.builder`.
- Any `Text` inside a `Row` must be in `Expanded`/`Flexible`. Use `maxLines` + `TextOverflow.ellipsis` for titles/IDs. Use `FittedBox(fit: BoxFit.scaleDown)` only for short numbers/labels (metric values, Hz, %).
- Text + trailing widget always goes in `AdaptiveHeaderRow`. Label/value pairs always go in `LabelValueRow`.
- Charts get height from the available space (clamped), and must look right in landscape.
- Medium/expanded widths use 2-column (or grid) layouts as listed in 2.4. Content is centered with a max width.
- Landscape works on every screen, including auth and the not-connected states.
- **Respect the user's text scale.** Do not clamp or disable `textScaler`. The app must work at 2.0.
- Touch targets are at least 48×48. Keep WCAG AA contrast: white on `#22C55E` only at 14px SemiBold or larger.
- Follow `design.md` §5 scroll reveal: use the existing `shared/widgets/scroll_reveal.dart` and respect `MediaQuery.disableAnimations`.
- Add proper loading (skeletons), empty, and error states where missing, using the same provider/future data. These are UI-only changes.
- Senior polish: consistent 4/8 spacing rhythm, a clear type hierarchy (one `heading` per section), subtle 200ms state transitions, `Hero` for the logo between splash → auth, `AnimatedSwitcher` for login ↔ signup ↔ forgot-password form changes, haptic-free and calm. Don't over-animate.

After each screen, report which file(s) changed and what you did.

---

## 4. Part B: Two authentication rules (the ONLY allowed logic changes)

Only these files may have logic changes for Part B:
- `lib/features/authentication/data/auth_repository.dart`
- `lib/features/authentication/presentation/auth_provider.dart`
- `lib/features/authentication/domain/user_model.dart` (only if needed)
- `lib/core/router/app_routes.dart` + `app_router.dart` (one new route and one new redirect condition)
- `lib/features/authentication/presentation/auth_page.dart` + a new `verify_email_page.dart`
- The matching tests in `test/unit/auth_repository_test.dart` and `test/widget/auth_page_test.dart`

Do not change how profiles are stored in Firestore (`users/{uid}` document shape stays the same).

### 4.1 Rule 1: Email verification is required before anyone can use the app

Current state: `register()` creates the Firebase user and the app treats them as fully authenticated immediately. Nothing calls `sendEmailVerification()` and nothing checks `emailVerified`.

Required behavior:
1. **Sign up:** after `createUserWithEmailAndPassword` succeeds and the profile document is created (keep the existing `_createUserProfile` + rollback logic), call `user.sendEmailVerification()`. The user must **not** get into the app.
2. **Gate:** add `AuthStatus.emailNotVerified` (or an `isEmailVerified` flag on the provider). Whenever a signed-in Firebase user has `emailVerified == false`, the router must redirect to a new route `AppRoutes.verifyEmail` (`/verify-email`). Onboarding, the dashboard, and all shell routes must be unreachable until verified. Apply this in `_globalRedirect` **before** the existing profile-complete check. Keep the rest of the redirect logic unchanged.
3. **Login:** if the account exists but is not verified, do not let it in. Send the user to the verify-email screen (they stay signed in so they can resend and check). Show the message: "Please verify your email address. We sent a link to {email}."
4. **Verify-email screen** (`verify_email_page.dart`, styled with the new design system and the logo):
   - Shows the email address the link was sent to.
   - "I've verified my email" button: calls `currentUser.reload()`, then re-reads `emailVerified`. If it is true, call `getIdToken(true)` to refresh the token, update provider state, and continue the normal flow (onboarding if the profile is incomplete, otherwise the dashboard). If it is false, show "Email not verified yet. Check your inbox and spam folder."
   - "Resend email" button: calls `sendEmailVerification()` with a 60-second cooldown shown on the button. Handle `too-many-requests` with a friendly message.
   - "Use a different account" / "Sign out" button: calls the existing `logout()`.
   - Optional: poll `reload()` every 5 s while the screen is visible (stop in `dispose`), so it continues automatically after the user taps the link.
   - Responsive like every other screen.
5. **App start:** when `authStateChanges` emits a user, check `emailVerified` (after `reload()`). Unverified users land on `/verify-email`, not onboarding.
6. Add error-message mappings in `_getErrorMessage` for any new codes (`too-many-requests` already exists).
7. **Existing accounts:** accounts created before this change are unverified too. They will be asked to verify on next login. This is intended. Mention it in the final report.
8. **Recommended hardening (report it, and apply only if I approve):** Firestore rules can require `request.auth.token.email_verified == true` for the `users` and session collections. This needs a rules deploy, so propose the exact rule diff but **do not edit rules files** without my approval.

### 4.2 Rule 2: The same email can never create a second account

Current state: in `auth_repository.dart`, `register()` catches `email-already-in-use` and calls `_recoverExistingAccount(email, password, displayName)`. That method **signs the person into the existing account** and returns success, so the UI shows "Account created successfully." for an email that was already registered. This behavior must go.

Required behavior:
1. **Remove the recovery path** from `register()`. On `email-already-in-use`, throw `AuthException` with the message "An account with this email already exists. Please log in or reset your password." Do not sign in, do not create or overwrite any Firestore profile, and do not call `_rollbackCreatedUser` on the existing account. Make sure the rollback only ever deletes a user **this** call created, which is already true since `createdUser` is null in that path, but keep it that way.
2. **Normalize emails** before every auth call (register, login, reset, resend): `email.trim().toLowerCase()`. Firebase compares emails case-insensitively, but normalizing keeps Firestore `email` fields consistent.
3. **UI:** on the sign-up form, when this error occurs, show the error banner and offer two inline actions, "Log in instead" (switches to the login form, keeping the email filled in) and "Reset password" (opens the forgot-password form with the email filled in).
4. **Firebase console check (manual, tell me in the report):** in Firebase Console → Authentication → Settings → User account linking, the setting must be **"Link accounts that use the same email"** (the default), *not* "Create multiple accounts for each identity provider". Otherwise Firebase itself can allow duplicates across providers.
5. Delete `_recoverExistingAccount` if it becomes unused. Keep `_rollbackCreatedUser` for real orphan cleanup when profile creation fails after a *new* user was created.
6. Update `test/unit/auth_repository_test.dart`. Add tests for:
   - registering an existing email throws `AuthException('email-already-in-use')` and does not sign in
   - registering sends a verification email
   - an unverified user is not treated as fully authenticated

---

## 5. Verification (required before you say you're done)

1. `flutter analyze`: no new errors or warnings.
2. `flutter test`: all tests pass, including updated auth tests.
3. Add `test/widget/responsive_layout_test.dart`. It pumps each main screen with mocked providers at these sizes: **360×640, 412×915, 800×1280, 915×412 (landscape), 1280×800**, each at **text scale 1.0, 1.3, and 2.0**. The test must fail on any `RenderFlex overflowed` error, via `tester.takeException()` / `FlutterError.onError`.
4. Dark mode: pump the same screens with `AppTheme.dark()` and confirm no light-background/white-text combinations remain.
5. Manual checklist for me to run on the emulator/device. List it in your report:
   - Sign up with a new email → verification email arrives → app is blocked on /verify-email → click link → "I've verified" → onboarding.
   - Sign up again with the same email (any letter case) → "account already exists" error, no login.
   - Log in with an unverified account → verify-email screen.
   - Firestore: profile, sessions, history still load and save.
   - Backend: run analysis on the Results screen → result appears.
   - BLE: scan, connect, live waveform, start/stop session.

---

## 6. Final output

- A list of every file changed or added.
- A short summary of the changes per screen.
- An explicit statement that no integration or business logic was changed **outside Part B**.
- For Part B, show the exact diff of every logic change in `auth_repository.dart`, `auth_provider.dart`, `app_router.dart`, and `app_routes.dart`, with a one-line reason for each.
- The manual Firebase Console check (4.2 point 4) and the proposed Firestore rule (4.1 point 8), listed as actions for me.
