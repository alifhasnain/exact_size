---
id: FEAT-008-DESIGN
title: Fill vs fit modes (crop screen, result screen notices) — lean design (impeccable, gate G3)
status: Proposed
version: 0.2
updated: 2026-12-04
links: [FEAT-008, FEAT-008-TECH, FEAT-008-TASKS, FEAT-002, FEAT-006, FEAT-015-DESIGN, PRODUCT.md]
---

# Fill vs fit modes — lean design

Lean pass (CLAUDE.md, Budget, Product Owner 2026-11-21): one short pass on Material 3 and the Booth theme (`lib/ui/booth.dart`). There are no image comps, no reviewer subagents and one round only. This is a **refinement** of the shipped crop screen (`.impeccable/surfaces/lib-features-crop-presentation-crop-screen-dart.md`, mode Operate), so the booth world stays as it is: maroon curtain, cabin canvas, chrome-pale keys on the control plate, one flash-amber Continue key. No code changes in this task. T14 to T18 build it.

**Scope.**
- Crop screen: the mode control, the Fit canvas, the notices, the tools hidden in Fit, and the combined confirmation.
- Result screen: the notice order and the preview outline.
- Unchanged: the three-row check and its verdict (FR-25), the export panel, the target screen.

## Direction: same booth, a second print size
The booth already promises "the print drops out exactly to spec". Fit is the same print with the photo placed whole on white photo paper. Fill is the familiar cut-to-frame print.
- The control is a two-position selector on the panel, like a booth's print-format switch. It is not a new toolbar.
- The canvas shows the paper honestly: white where the borders will be.
- Nothing new gets the flash amber. Continue stays the only amber key.

## Crop screen layout (reading order = focus order = TalkBack order)
The panel order, top to bottom:

1. **Mode control** (new): it is first in the panel because it changes everything below it.
   - Form: a Material 3 `SegmentedButton<FitMode>` with two segments. It is full width in the panel (and in the 340 dp landscape panel), with a minimum height of 48 dp.
   - Segments are "Fill" (icon `crop`) and "Fit" (icon `fit_screen`). Each has a visible text label and an icon. In LTR, Fill is on the left (start); `Directionality` puts it on the right in RTL.
   - Selected segment: the chrome-pale `Booth.key` fill with `Booth.onKey` text and the M3 check mark. The selected state is shown by the check, not only by colour (FR-30).
   - Unselected segment: transparent, with a 1.5 dp `Booth.text` border at 60% (the `BoothSpecCell` outline) and `Booth.text` label.
   - Semantics: the group label is `fitModeGroupLabel`. Each segment carries its hint (`fitModeFillHint` / `fitModeFitHint`) and a selected state. A change sends `fitModeSelectedFill` / `fitModeSelectedFit` once (`ModeAnnouncement`, T07).
2. **Hint line** (new): under the control, the hint for the **selected** mode, in `bodyMedium` and `Booth.text`. It is always visible, so the meaning of "Fill" and "Fit" never depends on a tooltip. It is not a live region: the mode announcement already speaks.
3. **Notices** (the existing `BoothNotice` live region). The order is fixed:
   1. Fit with borders: `fitBordersSides` or `fitBordersTopBottom` (icon `border_outer`), with the percent as a placeholder.
   2. Fit with the same shape: `fitSameShape` (icon `info_outline`), in place of 1 and the form-rule line.
   3. The enlargement notice, as now. In Fit it uses the content scale (FR-22).
   4. Animated and limited-precision notices, as now.
4. **Form-rule line** (new, Fit with borders only). It is outside the live region, because it does not change with the percent. It is a plain line with a leading icon, not a card, so the panel stays short:
   - FR-19: `fitFormRuleNote` with icon `rule`, `bodyMedium`, `Booth.text`.
   - FR-20 (Should), when the applied preset has a background note: `fitPresetBackgroundNote` replaces it, with icon `warning_amber_rounded`. The stronger icon carries the difference; the text says it too.
   - It never blocks Continue.
5. **Control plate.**
   - Fill: as shipped (rotate, zoom, move, then Centre and Reset).
   - Fit: only the rotate group (two keys) stays. Zoom, move, Centre and Reset are not built, rather than disabled, so no dead keys reach TalkBack (FR-17, OQ-T1).
   - The rotate group stays first in the `Wrap`, so it does not jump sideways when the mode changes.
6. **Print slot and Continue**, as shipped. In Fit, `CropPrint` shows the white paper with the whole image in the content rect. The thumbnail is the exact output shape.

## Fit canvas (FR-16, FR-31)
- The frame follows FEAT-002 FR-4 (same `CropFrameLayout`, extreme ratios included). The dim outside the frame and the two-tone outline are unchanged (FEAT-002 NFR-4). The outline therefore marks the paper's edge on any photo or background.
- Inside the frame: opaque white (`#FFFFFF`, the real border colour) where the borders will be. The whole image is painted into the on-screen content rect by the existing `paintPhoto`.
- There is no extra line between the image and the white, because the canvas shows the output as it will be. A photo with a white background therefore merges into the border here, exactly as in the file.
- There are no corner marks or gestures, and no move, zoom or handle semantics.
- Live update on toggle, rotation and target change is a repaint only (300 ms budget, tech section 9).
- Text alternative: `fitCropAreaLabel(W, H)` with borders, `fitSameShape` without. These are technical facts only and never describe the picture.

## Combined confirmation (FR-21, FR-11)
The existing `AlertDialog` is reused, so there is one dialog and one action pair: "Choose another photo" and "Continue anyway". The content is one or two paragraphs, in this order:
1. When the image is small (`FitLayout.small`): `fitSmallConfirm(percent)`.
2. When the enlargement is strong: `cropConfirmEnlarge(factor)`, unchanged.

`fitSmallConfirm` becomes a **statement without a question**. Each paragraph then reads well alone (small only: the action buttons ask), and together they end with the single "Continue anyway?" of the enlargement line. No string is concatenated: these are two `Text` paragraphs in a `Column`.

Fill keeps today's dialog. Fit is never blocked.

**Booth look (0.2, Product Owner 2026-12-04: the stock dialog read as too basic).** The dialog route sits outside the crop screen's booth theme, so it showed the default dark grey card with teal text buttons. `BoothDialog` (`lib/ui/booth.dart`) fixes this for every crop-step dialog, including the render-error dialog. Strings, order and behaviour are unchanged, and it stays an `AlertDialog`.
- The card is the control-plate maroon with a hairline border.
- Each paragraph is a row with the icon of its panel notice: `border_outer` for a small image, `warning_amber_rounded` for a strong enlargement, `error_outline` for an error.
- The keys are stacked and full width, at least 48 dp, because the labels run long in every language. "Choose another photo" is the pale chrome key (the suggested choice) and "Continue anyway" is the outlined key.
- No amber: the flash amber stays reserved for Continue.

## Result screen (FR-23, FR-24, OQ-T7)
- **Notice order** (`noticeOrder` in `spec_check_view.dart`). It is a fixed list with the most consequential first:
  1. `formatChanged`
  2. `qualityLowered`
  3. `bordersAdded`: `noticeFitBorders`, icon `border_outer`
  4. `transparencyFlattened`
  5. `paddingAdded`
  6. `narrowRange`

  `bordersAdded` is shown in addition to, never instead of, the byte-padding notice (FR-28).
- **Caveat line:** `checkCaveat` is already always shown after the notices, so FR-24 needs no change.
- **Preview outline:** the hairline stays outside the image bounds, and its alpha goes from 0.3 to **0.5** (about 4.5:1 on the curtain, OQ-T7). It is drawn for every result (Fill too), so the Fill result goldens are re-recorded in T14. It never touches image pixels.

## Large font, RTL, targets, contrast
- **200% font (360 × 640 dp):**
  - The segment labels are one short word each, so they do not wrap.
  - The hint, the notices and the form-rule line wrap.
  - The panel already scrolls inside its half-height box, and landscape uses the 340 dp side panel.
  - Nothing is clipped, and there is no horizontal scroll.
- **RTL (Arabic):**
  - Segments, hint, notices and form-rule line follow `Directionality`.
  - The border axis is physical in the text ("sides", "top and bottom", FR-32) and in the canvas. The content rect is never mirrored (FR-7).
  - The percent and the W × H are bidi-isolated placeholders (Western digits).
  - Icons `crop`, `fit_screen`, `border_outer`, `rule` and `warning_amber_rounded` are not mirrored, because none points in a reading direction.
- **Targets:** each segment is at least 48 × 48 dp; the rotate keys are unchanged.
- **No colour-only status:**
  - Mode: the check mark and label.
  - Notices: icon plus text.
  - Stronger form rule: a different icon plus its own text.
- **Contrast:** only existing Booth pairs meeting WCAG AA are used: `Booth.text` on `curtain`, `plate` and `notice`, and `Booth.onKey` on `key`. The segment outline is at 60% like `BoothSpecCell`, a non-text element above 3:1. There is no text with alpha.

## Final English wording (PRD section 8, 15 keys)
| Key | Final text | Change from the PRD draft |
|---|---|---|
| `fitModeGroupLabel` | "Image mode" | — |
| `fitModeFill` | "Fill" | — |
| `fitModeFillHint` | "Crops the edges so your image fills the whole picture." | Clearer than "so the picture is full"; uses the same "image" and "picture" words as the other keys |
| `fitModeFit` | "Fit" | — |
| `fitModeFitHint` | "Keeps your whole image and adds white borders." | — |
| `fitBordersSides` | "White borders will be added at the sides. Your image fills {percent} of the picture." | — |
| `fitBordersTopBottom` | "White borders will be added at the top and bottom. Your image fills {percent} of the picture." | — |
| `fitFormRuleNote` | "Some forms do not allow borders or need a plain background. Check your form's rules." | — |
| `fitPresetBackgroundNote` | "This form has a background rule. Borders may not meet it." | — |
| `fitSmallConfirm` | "Your image will fill only {percent} of the picture and may be hard to see." | The question is dropped (combined dialog, above) |
| `fitSameShape` | "Your image already has this shape, so Fill and Fit look the same." | — |
| `fitCropAreaLabel` | "Whole image shown in a {width} × {height} px picture, with white borders." | — |
| `fitModeSelectedFill` | "Fill selected." | — |
| `fitModeSelectedFit` | "Fit selected." | — |
| `noticeFitBorders` | "White borders were added to keep your whole image." | — |

`{percent}` is a formatted percentage that includes its sign (for example "8%"), the same as `cropAreaState`, so each language places the sign. The rendered English is unchanged.

Reused as is: `cropConfirmEnlarge`, `cropButtonContinueAnyway`, `cropButtonChooseAnother`, the enlargement notices and `checkCaveat`.

Claim check (FR-26, FR-28):
- No key says or implies compliant, accepted, approved, official, guaranteed or form-ready.
- "allow" appears only in `fitFormRuleNote`, as a warning that some forms do not allow borders.
- No key uses "padding".

The T11 banned-claim test covers all 15.

## Copy for the Product Owner to read (OQ-12)
These three lines are consumer-protection wording, so the Product Owner reads them before G3:
- `fitFormRuleNote`: "Some forms do not allow borders or need a plain background. Check your form's rules."
- `fitPresetBackgroundNote`: "This form has a background rule. Borders may not meet it."
- `noticeFitBorders`: "White borders were added to keep your whole image."

No store text mentions borders in R1. If a later store listing does, it gets legal review first: `[PLACEHOLDER: counsel]`.

## Key states for T20 (phone screenshots, synthetic images)
1. **Fill:** default after a pick. The control shows Fill selected with its hint, and the full tool plate is shown.
2. **Fit, side borders:** a portrait image on a landscape target. The borders notice and the form-rule line show, and only the rotate keys remain.
3. **Fit, top and bottom, small share:** a wide strip in a square (AC-6.1, 8%), with the combined confirmation open on the small-share paragraph.
4. **Fit, same shape:** the same-shape notice, with no borders and no form-rule line.
5. **Result with borders:** the borders notice in order after the other notices, the caveat line, and the 0.5 outline around the white borders.
6. **Fit at 200% in Arabic:** state 2 with the reflowed panel. RTL and the physical border words are checked here.

## Decisions for the Product Owner (G3)
1. **Labels (OQ-8):** "Fill" and "Fit", each with a visible hint line for the selected mode.
   - Alternative: "Crop to fill" and "Keep whole image" as the segment labels. They are clearer alone, but they are long and wrap at 200% in hi and ar, and they make the control two lines tall.
   - Recommendation: the short labels plus the always-visible hint. The hint carries the meaning; the reviewer glossary (FR-33) protects it in translation.
2. **Placement:** the mode control is the first item in the panel, above the notices.
   - Alternative: in the app bar beside the size cell. It is too narrow at 200%, and it would be far from the notices it changes.
3. **`fitSmallConfirm` without a question**, so the combined dialog asks once.
4. **Form-rule line as a plain line**, outside the live region, and not a card. It keeps the panel short and avoids a third announcement.
5. **OQ-12 copy** as listed above.
6. **Outline alpha 0.5** on every result preview (already decided in OQ-T7; listed so the golden change is expected).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-04 | First draft (FEAT-008-T10, lean impeccable pass) |
| 0.1 | 2026-12-04 | Accepted by the Product Owner (gate G3). T11 note: `{percent}` carries the % sign; no visible change |
| 0.2 | 2026-12-04 | Booth look for the crop-step dialogs (`BoothDialog`), requested by the Product Owner at G-final; minor, no copy change |
