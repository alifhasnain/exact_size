---
id: FEAT-015-DESIGN
title: Failure screen with suggestions (result screen failure branch) — lean design (impeccable, gate G3)
status: Proposed
version: 0.1
updated: 2026-12-01
links: [FEAT-015, FEAT-015-TECH, FEAT-015-TASKS, FEAT-006-T10-DESIGN, FEAT-004, FEAT-008, PRODUCT.md]
---

# Failure screen with suggestions — lean design

This is a lean impeccable pass (CLAUDE.md, Budget):
- One short pass on Material 3 and the existing Booth theme (`lib/ui/booth.dart`).
- No image comps, no reviewer subagents, one round.
- Claude builds it in Flutter in T15–T17, and the Product Owner reviews the T20 phone screenshots.
- All content is synthetic.

**Mode and platform:** Operate, because the user reads what went wrong and then picks one next step. Android, Material 3, portrait phone; the page scrolls.

**Scope:**
- Only the **failure branch** of the result screen changes: today a `BoothNotice` with the FEAT-004 message, then Back.
- The running branch, the success branch (except notice order, see "Result screen notice order") and `ExportPanel` stay as shipped.
- **No code change in this task. No new string:** every text below is a T13 key or an existing key.

## Direction: the booth's "retake" card
This is the same booth world as the crop and check screens. When a print can't be made to the order, the booth doesn't just say "error". It shows a small retake card: what went wrong, what might work, and the always-there ways out.
- **Palette:** curtain-maroon shell and `Booth.plate` surfaces.
- **Flash-amber key:** at most one, and only on the most useful step, never on Back.
- **Status:** always icon plus words. No colour-only state. No text drawn with alpha.
- **Spacing:** same rhythm as the check screen: 24 dp page padding, 16 dp between blocks, radius 16 plates, radius 12 notices.

## Layout (reading order = focus order = TalkBack order)
```
┌──────────────────────────────────┐
│ ←                                │  app bar, no title (Back = pop to crop)
│ ┌──────────────────────────────┐ │
│ │ ⚠ We can't get this image    │ │  1 message: BoothNotice, error_outline,
│ │   down to 50 KB at this      │ │    FEAT-004 / FEAT-015 text, live region
│ │   size. Closest: 61.3 KB.    │ │
│ └──────────────────────────────┘ │
│ ◌ Checking options               │  2 probing line (only while probing)
│ ┌──────────────────────────────┐ │
│ │ [ Make a JPEG instead      ] │ │  3 options plate (Booth.plate)
│ │   Only if your form accepts  │ │    ≤ 2 conditional items
│ │   JPEG.                      │ │    a switch = key + caveat lines
│ │ ──────────────────────────── │ │
│ │ 💡 A photo with a plain       │ │    the tip = text with icon, no key
│ │   background and even light  │ │
│ │   makes a smaller file.      │ │
│ └──────────────────────────────┘ │
│ [ Edit target                  ] │  4 fixed actions
│   A smaller picture size makes   │    size info line under Edit target
│   a smaller file. Change it …    │
│ [ Choose another photo         ] │
│              Back                │
└──────────────────────────────────┘
```

1. **Message.** The current `BoothNotice` (icon `error_outline`, `Booth.notice` fill) with `OutcomeMessages.failure(...).message`.
   - It sits in `Semantics(liveRegion: true)` exactly as now, so it is announced first and at once (FR-2, AC-1.4).
   - The texts come from T13:
     - `TOO_DEGRADED`: `outcomeTooDegradedWithSize`, or `outcomeTooDegraded` when the size is unknown.
     - `NO_FIT`: `outcomeNoFitNarrow`.
     - Other size reasons: `outcomeCantReach*`, with or without "Closest".
   - It must not move or change while the probe runs.
2. **Probing line** (only while `CompressionDone.probing`):
   - A row with a 16 dp `CircularProgressIndicator` (stroke 2, `Booth.text`) and `suggestChecking` in `bodyMedium`, `Booth.text`, start-aligned.
   - **Reduced motion** (`MediaQuery.disableAnimations`): a static `hourglass_empty` icon replaces the spinner.
   - Not a live region, so the message is not announced twice.
   - When the probe ends, the line is replaced in place by block 3, or by nothing.
3. **Options plate.** It appears only when `suggest()` returns items or `noneLeft`. `Booth.plate`, radius 16, padding 16, items separated by a 1 dp divider (`Booth.text` at 20%, as on the check slip).
   - **Switch item** (`formatJpeg`, `modeFill`):
     - A full-width key, min height 48 dp, with the label `suggestJpeg` or `suggestFill`.
     - The first switch item is the screen's only **flash-amber** key (`FilledButton`, `Booth.flash` / `Booth.onFlash`). A second switch item (rare: JPEG and Fill together) is a chrome `FilledButton.tonal`.
     - Under the key, its caveat lines in `bodySmall`, `Booth.text`, one `Text` per line:
       - JPEG: `suggestJpegCaveat`, then `suggestJpegTransparent` if flattened (FR-8), then `suggestJpegLowerQuality` if the quality was lowered (FR-9).
       - Fill: `suggestFillCaveat`.
     - Semantics: one node per item, button role. The label is the key text plus the caveat lines, in order, so TalkBack reads "Make a JPEG instead. Only if your form accepts JPEG." (FR-21). `excludeSemantics: true` on the inner texts.
     - While a switch run starts (`switching`), every switch key is disabled. One tap gives one run (FR-24).
   - **Tip item** (`tipPhoto`): a row with a `lightbulb_outline` 20 dp icon (decorative) and `suggestTipPhoto` in `bodyMedium`. It is not a key and needs no action; Choose another photo below covers it (FR-14).
   - **None left** (`noneLeft`): a `BoothNotice` with `info_outline` and `suggestNoneLeft` inside the plate's place. No plate around it, because it is a statement, not an option (FR-15).
4. **Fixed actions** (always present and enabled from the first frame, also while probing; FR-2, FR-19):
   - **Edit target:** a full-width key, 48 dp, label `actionEditTarget`. It is the flash-amber key **only when no switch item is shown**; otherwise it is chrome tonal. Under it, `editTargetInfo(direction)` (`editTargetSmaller` or `editTargetLarger`) in `bodySmall`. That text is part of the button's semantics label (FR-13). It is left out when there is no direction.
   - **Choose another photo:** chrome `FilledButton.tonal`, full width, existing `cropButtonChooseAnother`.
   - **Back:** a centred `TextButton` with the Material back label (as now). It pops to the crop step with the photo and spec kept, and the tried list kept (OQ-T4).

**Announcement:** when the items become ready after a probe, one polite `SemanticsService.announce` of `suggestReady(count)`. Focus does not move (FR-21). Nothing is announced when there are no items.

## States
| State | Message | Block 2 | Block 3 | Amber key |
|---|---|---|---|---|
| PNG too big, probing | `outcomeCantReach*` with Closest | Checking options | — | Edit target |
| PNG too big, JPEG fits | same | — | JPEG key + caveat(s); tip | Make a JPEG instead |
| PNG too big, no fit or skipped | same | — | tip | Edit target |
| `TOO_DEGRADED` | `outcomeTooDegradedWithSize` | — | tip | Edit target |
| `ABOVE_MAX` | `outcomeCantReach*` | — | tip | Edit target |
| PNG too small, Fit with borders (after FEAT-008) | `outcomeCantReach*` | probing, then | JPEG key (if fits); Try Fill key | Make a JPEG instead |
| `BELOW_MIN`, Fill | `outcomeCantReach*` | — | — (no plate) | Edit target |
| `NO_FIT` | `outcomeNoFitNarrow` | — | — | Edit target |
| Chain used up | last failure's message | — | None-left notice | Edit target |
| Non-size failure (unsupported, memory, write, cancel) | as today | — | — | none: as today, Back only (FR-1) |

**Switched run:** a tap on "Make a JPEG instead" shows the existing running branch (progress and Cancel). Then:
- On success, the check screen shows the run's spec (Format row JPEG) and the format-changed notice.
- On failure, this screen shows again with the tried list updated.
- Cancel pops to the crop step (AC-2.5).

## Result screen notice order (success branch)
Notices stay `BoothNotice` items in the check screen's notice block, before Save and Share (FEAT-006 FR-18). The order is fixed, with the most consequential first:
1. `formatChanged` (`swap_horiz`)
2. `qualityLowered` (`info_outline`)
3. `transparencyFlattened`
4. `paddingAdded`
5. `narrowRange` (`warning_amber`, as now)

FEAT-008's `bordersAdded` will go after `qualityLowered`. The order is a list in `SpecCheckView`, not the set's iteration order. No notice shows a number.

## Large font, RTL, targets, contrast
- **200% font:**
  - Keys are full width and their labels wrap; no key has a fixed height, only `minHeight: 48`.
  - Caveat and info lines wrap under their key.
  - The page scrolls, with nothing clipped and no horizontal scroll.
  - The probing row wraps its text beside the 16 dp indicator.
- **RTL (Arabic):** everything is laid out with start and end through `Directionality`. `error_outline`, `info_outline`, `lightbulb_outline`, `hourglass_empty` and `swap_horiz` are not mirrored (none points in a reading direction). Sizes in messages are already bidi-isolated (T13).
- **Targets:** every key and the Back text key has a 48 × 48 dp minimum.
- **No colour-only status:** the failure is an icon plus text; the amber key is also the first key and carries its label. Text pairs are existing Booth pairs that meet WCAG AA:
  - `Booth.text` on `notice`, `plate` and `curtain`;
  - `Booth.onFlash` on `flash`;
  - `Booth.onKey` on `key`.
- **No text with alpha.** Only the divider uses 20% alpha.

## Final English wording
There are no changes from T13. All texts are T13 keys or existing keys:
- `actionEditTarget`
- `suggestJpeg`, `suggestJpegCaveat`, `suggestJpegTransparent`, `suggestJpegLowerQuality`
- `suggestFill`, `suggestFillCaveat`
- `suggestTipPhoto`, `suggestNoneLeft`, `suggestChecking`, `suggestReady`
- `editTargetSmaller`, `editTargetLarger`
- `outcomeTooDegraded*`, `outcomeCantReach*NoSize`, `outcomeNoFitNarrow`
- `noticeQualityLowered`, `noticeFormatChanged`
- `cropButtonChooseAnother`, plus Material Back

Banned-phrase stems are checked by the T13 test. "accepts" appears only in `suggestJpegCaveat`, as a condition.

## Six key states for T20 (phone screenshots, synthetic images)
1. **Probing:** PNG too big, "Checking options" visible.
2. **Items:** PNG too big, the JPEG key with caveat lines, the tip, then the fixed actions.
3. **None left:** after a switched run fails again.
4. **`TOO_DEGRADED`:** message with the smallest size, tip, Edit target amber.
5. **Quality notice:** success screen with "the quality was lowered" before Save and Share.
6. **Format-change notice:** success after the JPEG switch, Format row reads JPEG.

## Decisions for the Product Owner (G3)
1. **Amber on the switch key.** "Make a JPEG instead" gets the flash-amber key when it is offered. Edit target is amber only when no switch is offered.
   - Alternative: Edit target is always amber.
   - Recommendation: amber on the switch, because it is the one-tap fix the probe has verified (NFR-3).
2. **Tip as text, not a key.** The photo tip has no own button, since "Choose another photo" already does that.
3. **Notice order:** format change first, then quality lowered, then FEAT-004's notices.
