---
id: FEAT-025-DESIGN
title: Ads with consent flow (pick layout, ad slot, explainer Ads section) — lean design (impeccable, gate G1)
status: Under Discussion
version: 1.1
updated: 2026-12-05
links: [FEAT-025, FEAT-025-TECH, FEAT-025-TASKS, FEAT-001, FEAT-016, PRODUCT.md]
---

# Ads with consent flow — lean design

Lean pass (CLAUDE.md, Budget, Product Owner 2026-11-21): one short pass on Material 3 and the Booth theme (`lib/ui/booth.dart`). No image comps, no reviewer subagents, one round. This is a **refinement** of two shipped screens (mode Operate): the pick screen (FEAT-001 G3) and the privacy explainer (FEAT-016). The booth world stays as it is: maroon curtain, the lit cabin plate with the amber primary key, the spec cell title, the plaque. No code in this task; T15 to T19 build it. Reference screenshot of the incumbent pick screen: real phone, 2026-12-05, landscape, no photo content.

## 1. Pick screen layout L-B (tech 2.3, FR-16, AC-2.1)

Today the cabin is centred between two `Spacer`s, so anything added below it would move every key. L-B anchors the content from the top and gives all flexible space to the bottom, where the ad goes.

Column order and gaps (inside the existing `SafeArea`, scroll view and 24 dp side padding):

| # | Element | Gap above | Rule |
|---|---|---|---|
| 1 | Spec cell title | 32 dp (unchanged top padding) | — |
| 2 | Cabin (keys) | `clamp(0.10 × viewport height, 24, 72)` dp | From the viewport height only, never from content, so it cannot change when the ad arrives |
| 3 | Plaque (privacy note) | 24 dp | Fixed |
| 4 | Privacy entry | 0 (as today) | — |
| 5 | `Spacer` | — | The only flexible space |
| 6 | `AdSlot` | 16 dp, only when an ad has loaded | Zero height otherwise (FR-17) |

- The ad takes space only from the `Spacer` (row 5). Rows 1–4 never move (AC-2.1).
- When there is no slack (small phone, 200% font, landscape), the column grows past the viewport and the ad sits below the privacy entry, reached by scrolling. The scroll offset stays 0, so still nothing moves.
- Cost: the cabin sits a little above the visual centre on tall phones instead of exactly centred. On a typical 2340 px phone the cabin top moves up by about 40 dp [Assumption]. This is the accepted trade for "nothing moves" (G1 decision below).

## 2. Ad slot (FR-16, FR-17, FR-19, AC-2.5, NFR-4)

- **Collapsed until loaded:** no placeholder, spinner, skeleton or message (FR-17). Loaded: 16 dp gap, then the banner.
- **Separation from the app:** a 1 dp hairline across the content width at the top of the slot, `Booth` outline colour at 24% opacity, then 8 dp, then the banner. The banner's own white card and its "Ad" badge do the rest. No extra visible "Advertisement" caption: the hairline plus the gap is enough to stop the banner reading as one of our keys, and a caption would add text to translate for no gain.
- **Size:** anchored adaptive banner at the content width (screen width minus the 2 × 24 dp padding), centred. Height comes from the SDK (about 50–60 dp on phones, T01 V11).
- **Insets:** inside the existing `SafeArea`, so it clears the gesture bar (FR-16).
- **Keyboard:** hidden while the keyboard is open (AC-2.3; the pick screen has no field today).
- **TalkBack:** one `Semantics` container labelled `adsSlotLabel` ("Advertisement"), read once after the privacy entry, never a focus trap (AC-2.5). If the platform view exposes many nodes (T01 V11 open), CR-10 applies.
- **Motion:** none. The slot appears in one frame; no slide or fade that would draw the eye from the keys.

## 3. Explainer Ads section (FR-7, FR-10, FR-32, F6, F7)

Added after part (f), same rhythm as the six parts above it:

1. 32 dp gap, then a 1 dp divider (outline at 24%). The divider marks that this part is about another company's code, not ExactSize's.
2. Title `privacyAdsTitle` "Ads": same `titleMedium` w600 header as the other parts.
3. Body `privacyAds` (8 dp below): same `bodyLarge`, line height 1.4. Its own 50-word cap (F6).
4. **Ad choices row** (16 dp below): a full-width tappable row, at least 56 dp tall (above the 48 dp floor), leading `tune` icon, label `adsChoices` "Ad choices", trailing chevron. Tap opens the vendor options form (FR-7). States:
   - `notAdFree` with options required: as described.
   - choice not needed in this region: row not tappable, no chevron, label plus the `adsChoicesNotNeeded` line below it in `bodyMedium` (CR-4).
   - `adFree`: row not tappable, no chevron, label replaced by `adsRemoved` "Ads are removed on this phone." (FR-27).
5. **Policy link** (8 dp below): a Material text button, start-aligned, label `adsPolicyLink` "Privacy policy" with a trailing `open_in_new` icon so the user knows it leaves the app (FR-10, F7). The URL stays `[PLACEHOLDER]` until the policy is hosted (OQ-10).
- **Neutral message:** a floating `SnackBar` with `adsChoicesUnavailable`, 4 s, no action (FR-9, F8). Shown for an options-form failure and for a link that no app can open (CR-3).

## 4. English copy for G1 (tech 8.4)

| Key | Text | Words |
|---|---|---|
| `privacyAdsTitle` | Ads | 1 |
| `privacyAds` | ExactSize shows ads from Google. Ads may use your phone's advertising ID. The ads are not personalised. ExactSize never gives ads your photos. | 22 |
| `adsChoices` | Ad choices | 2 |
| `adsChoicesNotNeeded` | No ad choice is needed where you are. Ads are not personalised. | 11 |
| `adsRemoved` | Ads are removed on this phone. | 6 |
| `adsChoicesUnavailable` | This can't open right now. Try again later. | 8 |
| `adsPolicyLink` | Privacy policy | 2 |
| `adsSlotLabel` | Advertisement | 1 |

- "Google" is the literal vendor name (ADR-008, F9). The advertising-ID sentence matches T01 V2: AD_ID is declared in the release manifest, so "may use" is accurate; ExactSize itself never reads it.
- All sentences are under 20 words; no ICU placeholders; none of the FEAT-016 banned phrases.

## 5. G2 screenshot list (one per key state, real phone, synthetic or no photo content)

1. Pick screen, slot collapsed (no ad loaded).
2. Pick screen with Google's sample banner loaded.
3. Consent form over the pick screen (UMP EEA debug geography).
4. Explainer Ads section, `notAdFree`.
5. Explainer Ads section, `adFree` (debug entitlement override).
6. Explainer Ads section in Arabic at 200% font. On the real phone, font scale is a setting change: Claude asks first (decision 2026-12-05).

## 6. Decisions asked at G1

- Layout **L-B** as above (default), or L-A (keeps exact centring, reserves an empty band; needs PRD CR-9).
- The slot separation: hairline plus gap, no visible caption.
- The English copy in section 4, including "Google" and the advertising-ID sentence.
- The G2 list in section 5.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | Lean G1 design pass |
| 1.0 | 2026-12-05 | Accepted by the Product Owner at G1 |
| 1.1 | 2026-12-05 | Copy table follows PRD 1.2: `adsChoicesUnavailable` and `adsChoicesNotNeeded` wording (T21 review, Product Owner chose to fix the English first). Under Discussion until the Product Owner accepts it |
