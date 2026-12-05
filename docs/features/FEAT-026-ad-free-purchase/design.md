---
id: FEAT-026-DESIGN
title: Paid ad-free upgrade (Remove-ads screen and explainer row) — lean design (impeccable, gate G1)
status: Proposed
version: 0.2
updated: 2026-12-05
links: [FEAT-026, FEAT-026-TECH, FEAT-026-TASKS, FEAT-025-DESIGN, FEAT-016, PRODUCT.md]
---

# Paid ad-free upgrade — lean design

Lean pass (CLAUDE.md, Budget, Product Owner 2026-11-21): one short pass on Material 3 and the Booth theme (`lib/ui/booth.dart`). No image comps, no reviewer subagents, one round. No code in this task; T11 to T14 build it, T15 checks it with one screenshot per key state.

**Mode: Operate, on purpose not Persuade.** The screen exists only for someone who already chose to look for it (FR-17, FR-18). It informs and completes a purchase; it does not sell. No hero art, no feature list, no badges, no "best value", no countdown, no guilt or scarcity wording. The incumbent booth world stays: maroon curtain, the explainer's type rhythm, the amber flash key reserved for the one primary action, the outlined quiet key, the notice line (icon plus text, never colour alone).

## 1. Remove-ads screen (route, FR-17, FR-19, FR-20, tech 2.5)

A pushed route in the same shell as the privacy explainer: `Booth.theme`, `Scaffold` with an empty `AppBar` (back arrow only, system Back works), scroll view, padding 24 dp at the sides, 8 dp top, 32 dp bottom, same maximum content width as the explainer. No ad view (FR-19), no link, no image, no field (FR-20).

Column, top to bottom:

| # | Element | Gap above | Style |
|---|---|---|---|
| 1 | Title `adFreeTitle` | — | `headlineSmall`, `Booth.text` (as the explainer title) |
| 2 | Benefit `adFreeBenefit` | 8 dp | `bodyLarge`, height 1.4 |
| 3 | Status area (only when there is a status) | 24 dp | `BoothNotice` line: icon (or a 20 dp progress ring) plus text on `Booth.notice`; `Semantics(liveRegion: true)` |
| 4 | Buy key `adFreeBuy` | 24 dp | `FilledButton`, full width, min height 56, amber `Booth.flash` on `Booth.onFlash` (the theme's primary); label may wrap to 2 lines, centred |
| 5 | Restore key `adFreeRestore` | 12 dp (24 dp if Buy is hidden) | outlined quiet key (`BoothDialog.quiet` style): full width, min height 52, `Booth.text` at 60% outline |
| 6 | Divider | 32 dp | 1 dp, outline at 24% (as the explainer's Ads divider) |
| 7 | Payment note `adFreePayNote` | 16 dp | icon `payments_outlined` 20 dp plus `bodyMedium`, row like `BoothDialog` rows |
| 8 | Account note `adFreeAccountNote` | 12 dp | icon `account_circle_outlined` 20 dp plus `bodyMedium` |

- **Price** appears once, inside the Buy label, exactly as Google Play formats it (FR-7), wrapped in a first-strong isolate (`'⁨$price⁩'`) so Arabic and Hindi layout never reorders it. TalkBack reads the button label, so the price is read with its currency (NFR-6). No separate price cell: a second copy of the price would be noise.
- **Amber stays the only primary.** Restore is never filled, so the eye goes to one action.
- **No layout trick for the status area.** It collapses when empty; the keys below it move down when it appears. That is acceptable here: no ad is on this screen and every status change follows a user tap or the first check.
- **Motion:** none, except the platform progress ring while checking.

### States (tech 2.5)

| State | Status area | Buy | Restore |
|---|---|---|---|
| `checking` (at most 10 s) | progress ring + `adFreeChecking` | hidden | shown, enabled |
| `offer(price)` | none | shown | shown |
| `pending` | `schedule` + `adFreePending` | hidden (AC-4.5) | shown |
| `done` | `check_circle_outline` + `adFreeDone` | hidden | hidden |
| `unavailable` | `info_outline` + `adFreeUnavailable` | hidden | shown |
| after Restore, nothing found | `info_outline` + `adFreeRestoreNone` (until the next tap) | as before | shown |
| after a failed purchase | `info_outline` + `adFreeError` (until the next tap) | as before | shown |
| Play sheet cancelled or Back | previous state, no message (FR-14) | as before | as before |

- Error states use the neutral `info_outline`, not a red error style: nothing here is the user's fault, and the state is carried by the text, never by colour alone (NFR-6).
- `done` keeps the title and benefit so the screen still says what happened; Back returns to the explainer, where the row is gone and the Ad choices row reads `adsRemoved`.
- While a Buy or Restore call runs, both keys are disabled (no double tap); no extra spinner, the status area already says "Checking…" for Restore.

## 2. Row in the explainer's Ads section (FR-17, FR-18, AC-6.3)

One row directly below the Ad choices row, built with the same row component and the same rules: full width, at least 56 dp tall, 12 dp vertical padding, leading icon, label, trailing chevron, no gap between the two rows (they read as one list), then the existing 8 dp and the Privacy policy link.

| Entitlement | Row |
|---|---|
| `notAdFree` | shown: `shopping_bag_outlined`, `adFreeRow` "Remove ads", chevron; tap opens the route |
| `unknown` | shown, same; the route opens in `checking` |
| `adFree` | not shown; the Ad choices row already reads `adsRemoved` (FEAT-025 FR-27), so nothing repeats |

- The icon says "this costs money" honestly; a "no ads" glyph would read like a setting switch.
- RTL: the leading icon sits at the right edge and the chevron mirrors (as the Ad choices row, already tested).
- This is the only way in (FR-18): no other entry, prompt, badge or SnackBar anywhere.

## 3. English copy for G1 (PRD section 8)

| Key | Text | Words | Change from the PRD draft |
|---|---|---|---|
| `adFreeRow` | Remove ads | 2 | — |
| `adFreeTitle` | Remove ads | 2 | — |
| `adFreeBenefit` | Pay once. ExactSize shows no more ads. | 7 | — |
| `adFreeBuy` | Remove ads for {price} | 4 | — |
| `adFreeRestore` | Restore purchase | 2 | — |
| `adFreePayNote` | Google Play handles your payment. ExactSize never sees your payment details. | 11 | **"card details" → "payment details"**: in Bangladesh many Play payments are carrier billing or a mobile wallet, not a card, so "card" was too narrow; matches the privacy policy draft ("We do not see your payment details") |
| `adFreeAccountNote` | Your purchase belongs to your Google account. On another phone, tap Restore purchase. | 13 | — |
| `adFreeChecking` | Checking your purchase… | 3 | — |
| `adFreePending` | Your payment is pending. Ads are removed when it completes. | 10 | — |
| `adFreeDone` | Thank you. Ads are removed. | 5 | — |
| `adFreeRestoreNone` | No purchase found for this Google account. | 7 | — |
| `adFreeUnavailable` | Buying is not available right now. Try again later. | 9 | — |
| `adFreeError` | Something went wrong. If you paid, tap Restore purchase. | 9 | — |

- Every sentence is under 20 words; no FEAT-016 banned phrase ("secure", "encrypted" and the rest); every string promises ad removal and nothing else (FR-30).
- `adFreeBuy` is the only key with a placeholder (`{price}`, a String from Play; isolates are added in code, never in the ARB). Claim-bearing keys carry C16 or C17 in `@description` (T11, T18).

## 4. Accessibility and layout checks (NFR-6, NFR-7)

- Targets: Buy 56 dp, Restore 52 dp, row 56 dp, all full width; 12 dp or more between keys.
- Focus and reading order: title, benefit, status, Buy, Restore, notes. The status area announces each change once (live region).
- 200% font on 360x640, Arabic: keys wrap to two lines rather than truncate; the price is never cut (NFR-7); the page scrolls.
- Contrast: `Booth.text` on `Booth.curtain` and `Booth.notice`, `Booth.onFlash` on `Booth.flash`, all AA already (booth palette).

## 5. G2 screenshot list (T15; one per key state, real phone, no photo content)

1. Explainer Ads section, `notAdFree`: Ad choices row and the Remove ads row.
2. Explainer Ads section, `adFree`: no Remove ads row, Ad choices reads `adsRemoved`.
3. Remove-ads screen, `checking`.
4. Remove-ads screen, `offer` with a price.
5. Remove-ads screen, `pending`.
6. Remove-ads screen, `done`.
7. Remove-ads screen, `unavailable`.
8. Remove-ads screen, after Restore with nothing found.
9. Remove-ads screen in Arabic at 200% font on 360x640, `offer`. On the real phone the font scale is a setting change: Claude asks first.

Shots 3 to 8 need Google Play answers. Until E1 to E4 exist, the only real states on the phone are `checking` and `unavailable` (a debug build is not on the test track). See decision 4.

## 6. Decisions asked at G1

1. The screen layout in section 1: one amber Buy key with the price in its label, outlined Restore, status as a booth notice line above the keys, notes below a divider.
2. The row in section 2, including the `shopping_bag_outlined` icon and hiding the row when ad-free.
3. The copy in section 3, including **"payment details" instead of "card details"** in `adFreePayNote` (a PRD section 8 copy change, minor).
4. How to get G2 shots 3 to 8 before Play is set up: **(a)** a debug-only scripted gateway, `--dart-define=EXACTSIZE_BILLING_FAKE=offer|pending|done|unavailable|restoreNone` (ignored in release like the existing entitlement override; a small tech.md addition), or **(b)** wait for E1 to E4 and take every shot from real Play answers in T17.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | Lean G1 design pass (FEAT-026-T10) |
| 0.2 | 2026-12-05 | G1 passed: the Product Owner delegated the design decisions ("do what you think is best"); sections 1 to 3 kept as written, copy table is final (PRD section 8 was draft copy for this pass), and decision 4 is option (a), built as an `integration_test` demo target with the fake gateway (test code only, no product code, no tech change). Status stays Proposed; only `/approve` sets Approved |
