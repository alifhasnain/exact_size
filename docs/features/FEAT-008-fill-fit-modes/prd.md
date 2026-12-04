---
id: FEAT-008
title: Fill vs fit modes
status: Implemented
version: 1.2
updated: 2026-12-04
links: [ROADMAP, BRIEF, RESEARCH, FEAT-002, FEAT-004, FEAT-005, FEAT-006, FEAT-007, FEAT-011, FEAT-015, FEAT-016, FEAT-018, FEAT-019, FEAT-020, FEAT-028, FEAT-029]
---

# FEAT-008 — Fill vs fit modes

## 1. Overview
FEAT-008 lets the user choose how the picture sits inside the target W×H on the crop screen. **Fill** (today's behaviour) crops the edges so image content covers the whole W×H. **Fit** keeps the whole image, scales it to the largest size that fits, centres it and fills the rest with white borders. The output is always exactly W×H, so the target, the KB range, the format and the export do not change. Fill stays the default, because borders can make a size-correct photo wrong for a form that wants a plain background. Everything runs on-device and offline.

**Release:** MVP, R1 Phase B, Should, roadmap effort 0.4 pw, RICE 8000, confidence 80% [Fact](docs/roadmap.md, FEAT-008 row). The scope below probably needs more than 0.4 pw: [Assumption] about 1.2 pw (section 11, OQ-3). The roadmap is not edited here.

**Terms** (the word "padding" already means something else in FEAT-004)
| Term | Meaning |
|---|---|
| Fill | Crop-to-fill: the whole W×H is covered by image content. Today's only mode [Fact](docs/features/FEAT-002-crop-resize/prd.md, section 1). |
| Fit | The whole oriented image is visible; borders fill the rest of W×H. |
| Borders / pad area | Pixels of the output that are not image content. User-facing word: "borders". |
| Byte padding | FEAT-004's COM-segment bytes added to reach a minimum KB (the "padding added" notice) [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-8). Unrelated to borders; the two notices stay separate (FR-28). |
| Content rect | The area of the output that holds the image (x, y, width, height). |
| Content share | Content-rect area divided by W×H. |

**Scope boundaries**
| Owned by FEAT-008 | Owned elsewhere (not duplicated here) |
|---|---|
| The mode choice, Fit geometry, white borders, Fit view on the crop screen, border notices and warnings | Crop frame, gestures, orientation, decode, resample algorithm, upscale rules: **FEAT-002** (extended, not replaced) |
| Change requests to the result screen (outline, notice, caveat) | Measuring and the three-row check: **FEAT-006**. KB window, encoding, byte padding: **FEAT-004**. Save and Share: **FEAT-007** |
| Strings for the above | Target values and validation: **FEAT-005**, **FEAT-011**. Translation workflow: **FEAT-019**. Metadata proof: **FEAT-018** |
| | Changing background colour or content: **FEAT-028**, **FEAT-029** (Later) |

## 2. Problem statement
**Who and what.** Applicants whose photo or signature has a different shape from the form's size. Today the crop screen always fills, so the user must cut something off: part of a head, or part of a signature [Fact](docs/features/FEAT-002-crop-resize/prd.md, section 1). FEAT-005 already accepts a very different aspect "with no notice in R1; FEAT-008 adds fit/pad later" [Fact](docs/features/FEAT-005-manual-target/prd.md, section 9).

**Evidence.** Imresizer offers fill (crop) and fit modes [Fact](docs/research/competitors.md, UX patterns; docs/research/competitors/imresizer.md). Research records nothing else about them: not the default, not the border colour, not how often users need Fit or how portals treat borders [Hypothesis, gap in research]. The roadmap's Reach of 4000 assumes 40% of users need pad-to-fit [Assumption](docs/roadmap.md, FEAT-008 row). No choice below is copied from Imresizer.

**The real risk: size-correct, form-wrong.**
- Many official photo forms ask for a plain white or light background [Assumption: Product Owner brief; no form is cited in docs/research/]. Borders can break such a rule, and for face photos they also make the face smaller, which some forms limit [Hypothesis].
- Research partly supports that content rules exist: circulars ask for a colour photo taken within three months, and passport reviews show content rejections [Fact](docs/research/competitors.md, A1). FEAT-011 already carries a `background` note code, so the product expects background rules [Fact](docs/features/FEAT-011-preset-library/prd.md, FR-3).
- FEAT-006 checks only pixels, KB and format, so a Fit file with borders would still read "Meets". That is honest for size and misleading for content unless the screen says so (FR-23 to FR-26).
- The vision's first-try metric counts size, KB and format only [Fact](docs/product/vision.md, Success metrics). A portal rejecting borders would not show up in it [Hypothesis].

**Other risks.**
- **Tiny result:** extreme shapes make the image a thin strip inside large borders (section 9).
- **Privacy:** Fill drops what is cropped out; Fit keeps everything, including background, bystanders and objects the user would have cropped. Users may upload more than they intend (section 10).
- **Translation:** "Fill" and "Fit" are ambiguous words, and no native reviewer exists [Fact](CLAUDE.md, Localization).
- **Effort:** earlier features ran 2 to 3 times over their first estimate [Fact](docs/features/FEAT-011-preset-library/prd.md, OQ-17).

## 3. Goals & success metrics
| Goal | Metric | Target |
|---|---|---|
| Nothing is cut off or stretched when the user chooses Fit | Share of Fit renders where every oriented source pixel contributes and the content aspect error is at most 0.5 px on the rounded axis | 100% of the generated test set |
| Fit does not hurt the first-try goal | Fit exports inside W×H and the KB range, in the CI run over presets and manual fixtures | at least 99%, same as the Phase A exit [Fact](docs/roadmap.md, Milestones) |
| Users always know borders were added | Fit outputs with borders that show the notice on the crop screen and on the result screen | 100% (UI test) |
| No surprise borders | New images that open in Fill | 100% |
| No hidden data | Fit outputs that pass the FEAT-018 JPEG and PNG allow-lists | 100% |
| Fill is unchanged | Fill pixel buffers equal to today's for the same inputs | byte-identical (regression gate) |
| Mode switch feels instant | Redraw after toggling, on the 2 GB emulator | median at most 300 ms [Assumption], best effort per the test-environment decision |
| Adoption (not measurable in R1) | Share of exports using Fit | not measured: no counters in R1, so the 40% Reach stays [Assumption] until closed-test interviews (OQ-10) |

**Non-goals**
- Stretch to exact W×H. It distorts faces and is never offered.
- Pad colour picker, transparent borders, blurred, mirrored or edge-colour fill (OQ-1).
- Background removal or replacement (FEAT-028) and face or background checks (FEAT-029).
- Free-ratio trimming before Fit, zoom or pan in Fit, top or bottom alignment (OQ-6).
- Choosing the mode automatically from the preset, the kind (photo or signature) or the ratio.
- Remembering the mode across sessions, or storing it in presets.
- A border line, shadow or watermark inside the output.

## 4. User stories
- **US-1** As an applicant, I want to keep my whole photo or signature with borders instead of cropping, so that nothing important is cut off.
  - **AC-1.1** Given an oriented 4000×3000 image and a 300×300 target, when I choose Fit and tap Continue, then the output is 300×300, the image is 300×225 and centred, and the borders are 37 px at the top and 38 px at the bottom.
  - **AC-1.2** Given an oriented 3000×4000 image and a 400×300 target, when I choose Fit, then the image is 225×300 with 87 px of border on the left and 88 px on the right.
  - **AC-1.3** Given Fit, when the render finishes, then every pixel of the oriented source contributed, no axis is stretched beyond 0.5 px of rounding, and all non-content pixels are opaque white.
  - **AC-1.4** Given a source with EXIF orientation 6 (stored landscape, displayed portrait) and a landscape target, when I choose Fit, then borders appear at the sides, not at the top and bottom, and the image is upright.
- **US-2** As a user, I want Fill to stay the default, so that I never get borders I did not choose.
  - **AC-2.1** Given a newly picked image, when the crop screen opens, then Fill is selected.
  - **AC-2.2** Given Fill, when I tap Continue, then the pixel buffer equals what FEAT-002 produces today for the same source, crop, rotation and target.
  - **AC-2.3** Given I chose Fit, when I start over with another image, then Fill is selected.
  - **AC-2.4** Given I chose Fit, when I go back and change W×H, then Fit stays selected for the same image and the geometry updates.
  - **AC-2.5** Given a preset is applied, when I switch modes, then the target step still shows "<form> · <kind>" and no value changes.
- **US-3** As a user, I want to switch modes without losing my work.
  - **AC-3.1** Given a Fill crop I set by drag and zoom, when I choose Fit and then Fill, then the previous cropRect and zoom are restored exactly.
  - **AC-3.2** Given Fit, when I rotate 90°, then borders and notice update live; given I then return to Fill, then Fill starts from `CropMath.initial` for the new rotation, which equals FEAT-002's rotate reducer at full cover (tech OQ-T5).
  - **AC-3.3** Given Fit, then no pan, zoom, corner handle, nudge or centre control is shown; Rotate stays.
- **US-4** As a user, I want to see the borders before I export, so that I decide with the real result.
  - **AC-4.1** Given Fit and borders exist, when the crop screen shows, then the whole image sits inside the frame with white borders and an outline visible on any background, and a text notice states the axis and the percent.
  - **AC-4.2** Given Fit and borders exist, when the result screen opens, then the preview shows the real output with a neutral outline just outside its bounds, and the borders notice and the caveat line appear before Save and Share.
  - **AC-4.3** Given a Fit output of exactly W×H, then the pixel-size row reads "Meets" and no fourth row exists.
  - **AC-4.4** Given any state, then no string says or implies the file is compliant, accepted or approved by a form.
- **US-5** As a user with a form that has a plain-background rule, I want a warning before I add borders, so that I do not upload a photo the form rejects.
  - **AC-5.1** Given Fit and borders exist, then one fixed non-blocking line says some forms do not allow borders and to check the form's rules.
  - **AC-5.2** Given the applied preset has a `background` note and Fit has borders, then the stronger line replaces the generic one.
  - **AC-5.3** Given Fill, then neither line is shown.
- **US-6** As a user choosing Fit for an extreme shape, I want a clear warning when my image becomes tiny.
  - **AC-6.1** Given a 4000×300 image and a 300×300 target, when I choose Fit, then the image is 300×23, the share reads 8%, and Continue asks for "Continue anyway".
  - **AC-6.2** Given a 2×100 px image and a 300×300 target, when I choose Fit, then the image is 6×300, the share reads 2% and the enlargement is 3.0×, and Continue shows one confirmation that lists both reasons with a single "Continue anyway".
  - **AC-6.3** Given a 4:3 photo and a 1000×10 target, then the share reads 1%, the frame still follows FEAT-002 FR-4, and output is exactly 1000×10.
- **US-7** As a user whose image already has the target shape, I want Fill and Fit to give the same result and to be told so.
  - **AC-7.1** Given a 4000×3000 image and a 400×300 target, then Fit shows no borders, no border notice and no form-rule line, shows the "same shape" note, and the buffer equals the Fill buffer at its initial crop.
  - **AC-7.2** Given a 1001×1000 image and a 300×300 target (zero borders after rounding), then no border pixel exists and no border notice shows.
- **US-8** As a user with a KB range, I want the same KB guarantee in Fit.
  - **AC-8.1** Given any preset or manual fixture, when run in Fill and in Fit, then each ends inside W×H and the KB window or returns FEAT-004's normal failure.
  - **AC-8.2** Given Fit with large flat borders and a minimum KB, when FEAT-004 must raise the size, then its byte-padding notice appears as today and is distinct from the borders notice.
  - **AC-8.3** Given a Fit export, then the file name matches `exactsize-<W>x<H>-<TOKEN>.<ext>` and contains no mode.
- **US-9** As a TalkBack or low-vision user, I want to switch modes and learn about borders without sight.
  - **AC-9.1** Given TalkBack, then the control is announced as a choice of two with the selected state, each option at least 48 dp, with its hint.
  - **AC-9.2** Given I change mode, then one polite announcement gives the new mode and the border notice.
  - **AC-9.3** Given 200% font and RTL, then the control and notices reflow without clipping, the control mirrors, and the image, frame and borders keep their physical positions.
- **US-10** As a non-English user, I want the new text in my language.
  - **AC-10.1** Given each of the 6 locales, then every new string exists, keeps placeholder names and ICU syntax, and shows Western digits in Arabic.
  - **AC-10.2** Given the banned-claim test, then no new English string contains "compliant", "certified", "official", "approved", "guaranteed" or "accepted".
- **US-11** As a privacy-minded user or an operator on a shared phone, I want Fit to add no hidden data and leave nothing behind.
  - **AC-11.1** Given a Fit output, then it passes the FEAT-018 JPEG and PNG allow-lists with no new marker or chunk, including no PNG `bKGD`.
  - **AC-11.2** Given airplane mode, then Fit works with no network wait.
  - **AC-11.3** Given the app is closed and reopened, then no mode, border geometry or share was stored, and no log or crash report holds one.

## 5. User flows
**Main flow**
1. The user picks an image and a target (FEAT-001, FEAT-005 or FEAT-011).
2. The crop screen opens in Fill, exactly as today (FR-2). The user sees what the frame crops.
3. The user chooses Fit. The screen shows the whole image inside the frame with white borders, the notice with the percent, and the form-rule line (FR-16, FR-18, FR-19).
4. Optionally the user rotates 90°; geometry and notices update live.
5. The user taps Continue. If the content share is under 25% or the enlargement is above 2.0, one confirmation appears (FR-21).
6. FEAT-002 renders once and hands a normal W×H buffer to FEAT-004 (FR-10, FR-27).
7. The result screen shows the preview with an outline, the borders notice, the caveat, the three rows and the export panel (FR-23 to FR-25). FEAT-007 behaves as today.

**Alternate flows**
- Choose Fill again: the earlier crop is restored (FR-4).
- Ratio already matches: Fit shows no borders and the "same shape" note (FR-13).
- Back from compression or result: mode and crop state are restored for the same image (FR-3, FEAT-002 FR-13).
- Change the target size: Fit stays and the geometry updates (AC-2.4).
- New image or start over: Fill (FR-2).

**Error flows.** No new outcome codes. FEAT-002 codes (`UNSUPPORTED_INPUT`, `CORRUPT_INPUT`, `SOURCE_UNAVAILABLE`, `IMAGE_TOO_LARGE`, `OUT_OF_MEMORY_HANDLED`, `INVALID_TARGET_DIMENSIONS`, `CANCELLED`) and FEAT-004 failures apply unchanged. The FEAT-002 FR-16 dimension assertion covers the composed buffer.

## 6. Functional requirements
Priorities are inside this feature; the roadmap rates the feature itself Should.

| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | The crop screen shall offer exactly two modes, Fill and Fit, as a single-choice control. No stretch mode shall exist. | US-1, US-2 | Must |
| FR-2 | Fill shall be selected whenever a new image enters the crop step (new pick, start over, app restart). In Fill, the pixel buffer shall equal today's FEAT-002 output for the same source, cropRect, rotation and target. | US-2 | Must |
| FR-3 | The mode shall live in memory for the current image only. It shall survive going back, a target change, rotation, font or language change and backgrounding, and shall never be written to disk, logs, settings or presets. `TargetSpec` and preset data shall gain no mode field. | US-2 | Must |
| FR-4 | Fill crop state (cropRect, zoom) shall be kept while Fit is active and restored exactly on return to Fill, if the manual rotation is unchanged. Rotation is shared by both modes. | US-3 | Must |
| FR-5 | Choosing a mode shall never change W, H, minimum KB, maximum KB or format. The preset row shall keep showing "<form> · <kind>" while its five values are unchanged [Fact](docs/features/FEAT-011-preset-library/prd.md, FR-13). The mode shall not be chosen automatically from a preset, a kind or a ratio. | US-2 | Must |
| FR-6 | **Fit geometry.** For oriented source w×h and target W×H the system shall use integer arithmetic. If `W×h <= H×w` the width is limiting: fw = W and fh = round half up of `h×W/w`. Otherwise fh = H and fw = round half up of `w×H/h`. The non-limiting side shall be clamped to at least 1 and at most W or H. | US-1 | Must |
| FR-7 | **Placement.** The content rect shall be centred: ox = floor((W−fw)/2), oy = floor((H−fh)/2). An odd leftover pixel goes to the right or bottom. Positions are physical and are not mirrored in RTL. Borders appear on one axis only (or none). | US-1 | Must |
| FR-8 | **Whole image, no distortion.** In Fit the cropRect shall be the whole oriented source, and the image shall be resampled to fw×fh with the derived side off by at most 0.5 px. | US-1 | Must |
| FR-9 | **Borders.** Every pixel outside the content rect shall be opaque white (R, G, B = 255; A = 255 when the buffer has four channels). The edge shall be crisp: no gradient, feather, blur, shadow, line, mirrored or generated content. | US-1 | Must |
| FR-10 | **One resample.** The system shall resample once from the decoded region to fw×fh with FEAT-002's pinned algorithm [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-9) and compose into the W×H buffer. FEAT-002 FR-7 shall apply with fw×fh in place of W×H, so the decode never reduces below fw×fh. The preview bitmap shall never be a render input. | US-1 | Must |
| FR-11 | **Output contract.** The buffer shall be exactly W×H, 8-bit sRGB, with FEAT-002's channel rules and the FR-16 assertion there. `hasTransparency` shall count content pixels only. The hand-off shall add `mode`, `contentRect` and `contentShare`; FEAT-004 receives a normal W×H buffer. | US-1, US-8 | Must |
| FR-12 | The result shall be deterministic on one device (FEAT-002 FR-12), and the geometry shall be a pure function of (oriented w, h, W, H). | US-1 | Must |
| FR-13 | When FR-6 and FR-7 give fw = W and fh = H (no borders), Fit shall show no border notice and no form-rule line, shall show the "same shape" note, and, for an exactly equal ratio, shall equal Fill at its initial crop. | US-7 | Must |
| FR-14 | Fit geometry shall use the oriented size: EXIF orientation 1 to 8 (FEAT-002 FR-3) combined with manual rotation (FEAT-002 FR-21), so borders land on the correct side. | US-1 | Must |
| FR-15 | The image's own alpha shall be kept (FEAT-002 FR-14). Borders stay opaque white. For JPEG output FEAT-004 flattens transparency onto white as today [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-12). | US-1 | Must |
| FR-16 | In Fit the crop screen shall show the whole image inside the frame at ratio W:H, with the frame rules of FEAT-002 FR-4 (including extreme ratios) and the two-tone outline of FEAT-002 NFR-4, so the border extent is visible on any background. It shall update live on toggle, rotation and target change. | US-4 | Must |
| FR-17 | In Fit the screen shall not present pan, zoom, corner-handle, nudge or centre controls, nor the TalkBack move and zoom actions, because they have nothing to do. Rotate shall stay. | US-3 | Must |
| FR-18 | When borders exist, the crop screen shall show an icon-plus-text notice that names the axis (sides, or top and bottom) and the content share as a whole percent from 1 to 99. It is announced politely when it changes. | US-4 | Must |
| FR-19 | When borders exist, the crop screen shall show one fixed non-blocking line: some forms do not allow borders or need a plain background, check the form's rules. It shall not appear in Fill or without borders. | US-5 | Must |
| FR-20 | When borders exist and the applied preset has a `background` note [Fact](docs/features/FEAT-011-preset-library/prd.md, FR-3), the stronger line "This form has a background rule. Borders may not meet it." shall replace the FR-19 line. The preset is read from the applied-preset reference in session state [Fact](docs/features/FEAT-011-preset-library/prd.md, FR-12). It never blocks. | US-5 | Should |
| FR-21 | When borders exist and contentShare is under 25% [Assumption], Continue shall require "Continue anyway". If FEAT-002 FR-11 also requires confirmation (enlargement above 2.0), one dialog shall list both reasons with one action. Fit is never blocked. | US-6 | Must |
| FR-22 | In Fit, `upscaleFactor` shall be `min(W/w, H/h)` (the content scale) and the FEAT-002 FR-11 thresholds and notice shall apply to it. | US-6 | Must |
| FR-23 | The result preview shall show the real output (borders included), decoded from the file as FEAT-006 FR-13 requires, plus a neutral hairline outline drawn outside the image bounds when borders exist, so white borders stay visible on a light screen. No overlay shall touch the image pixels. | US-4 | Must |
| FR-24 | When borders exist, the result screen shall show one icon-plus-text notice before the export actions, and the FEAT-006 caveat line ("pixels, KB and format are checked; some forms also check the photo itself") shall be shown, not optional. | US-4, US-5 | Must |
| FR-25 | The three-row check and its verdict logic shall not change. A Fit output of exactly W×H meets the pixel-size row. The verdict headline shall not say or imply that the form accepts borders. | US-4 | Must |
| FR-26 | No string added by this feature shall say or imply that the file is compliant, accepted, approved, official, guaranteed or form-ready. The banned-claim tests [Fact](docs/features/FEAT-016-on-device-privacy/prd.md, FR-5; docs/features/FEAT-011-preset-library/prd.md, FR-15) shall be extended to these strings. | US-4, US-10 | Must |
| FR-27 | FEAT-004 shall receive the composed buffer under its existing contract (FR-1 there) with the same KB window, search, failures and messages. FEAT-007 shall write the same bytes (FR-3 there) and the same name pattern; the mode shall not appear in the file name. | US-8 | Must |
| FR-28 | The borders notice shall not use the word "padding" and shall be shown in addition to, never instead of, FEAT-004's byte-padding notice. | US-8 | Must |
| FR-29 | The CI run of presets and fixtures [Fact](docs/features/FEAT-011-preset-library/prd.md, FR-20) should run each spec in Fill and in Fit and report any that end outside W×H or the KB range. | US-8 | Should |
| FR-30 | The mode control shall have visible text labels ("Fill", "Fit"), each with a short hint, targets at least 48 dp, a TalkBack selected state, and no meaning by colour alone. A mode change shall be announced once through a polite live region. | US-9 | Must |
| FR-31 | In Fit the crop area's text alternative shall give technical facts only, for example "Whole image shown in a [W] × [H] px picture, with white borders." It shall never describe what the picture shows. | US-9 | Must |
| FR-32 | All new strings shall be in `app_en.arb` with `@` descriptions and ICU placeholders, in the 5 other locales through `/l10n-translate`, status "AI-reviewed only", with no concatenation. Percent and dimensions are placeholders (isolates added in code, Western digits in Arabic). Border-axis words are physical ("sides", "top and bottom"), not "start" or "end". | US-10 | Must |
| FR-33 | The `/l10n-translate` reviewer brief for these keys should carry a glossary: Fill = crops the edges; Fit = keeps the whole image and adds borders. The back-translation review checks both meanings survive. | US-10 | Should |
| FR-34 | Mode, contentRect, contentShare and percents shall not be logged, put in crash reports or passed to any SDK; only enumerated outcome codes (extends FEAT-002 FR-24). No counter shall record the mode (OQ-10). | US-11 | Must |
| FR-35 | Borders shall exist only as pixels. Fit outputs shall pass FEAT-018 FR-1 (JPEG segment list) and FR-2 (PNG chunk list, no `bKGD`) and the canary tests, and the FEAT-018 matrix shall gain Fit rows. | US-11 | Must |
| FR-36 | The feature shall make no network call, request no permission and add no package or Gradle dependency off the reviewed list [Fact](docs/features/FEAT-016-on-device-privacy/prd.md, FR-8, FR-9, FR-10). "Crop with Fit" shall be added to the offline matrix. | US-11 | Must |
| FR-37 | The Fit view, control and notices are a real screen change: the Product Owner is told before design and it is designed with impeccable on the lean plan [Fact](CLAUDE.md, Implementation; Budget). Geometry, tests and strings may proceed first. | US-4 | Must |

## 7. Non-functional requirements
> Test environment: as in FEAT-002 section 7. Memory and reliability are checked on 2 GB emulators (API 28 and latest). Timing is best effort, measured on the emulator for information only.

| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | Mode toggle redraw at most 300 ms median [Assumption]. Final render stays within FEAT-002 NFR-1 (2 s median, 5 s p95 for a 12 MP source and a target up to 2 MP) [Assumption, carried over]. |
| NFR-2 | Memory | Peak memory with Fit stays within FEAT-002 NFR-2 (200 MB for 12 MP source and target up to 2 MP; 350 MB for a 24 MP target). Fit shall not hold a second full W×H buffer; Stage 6 may resample straight into the pre-filled canvas. |
| NFR-3 | Accuracy | Output exactly W×H on 100% of renders. Border pixels exactly 255 in the buffer. After JPEG encoding at or above FEAT-004's quality floor, border pixels at least 15 px from the content edge decode to at least 250 per channel (7 px when 4:4:4 is used) [Fact](FEAT-008-TASKS Test record, T06: JPEG works in 16×16 blocks in 4:2:0 and 8×8 in 4:4:4, so ringing stays inside the block that holds the content edge). |
| NFR-4 | Accessibility | FR-30 and FR-31; text scales to 200%; WCAG AA contrast for the outline and notices [Assumption: project target, as FEAT-006 NFR-2]; no information by colour alone. |
| NFR-5 | Offline / poor network | Fully offline; no network call (FR-36). |
| NFR-6 | Localisation | en, es-419, pt-BR, hi, id, ar (RTL, Western digits 0-9) [Fact](CLAUDE.md, Localization). Translations "AI-reviewed only", never "native-quality". Messages short and plain. |
| NFR-7 | Privacy | Section 10. |
| NFR-8 | Testability | Geometry is a pure function with table-driven tests (orientation 1 to 8, landscape, portrait and square targets, extreme ratios, 1×1 source). A golden-pixel determinism test and a pad-exactness test. Synthetic images only. |
| NFR-9 | Reliability | No crash or ANR on ratios from 1:10000 to 10000:1, 1×1 sources, 24 MP targets in Fit, rapid toggling and double-tap on Continue. |
| NFR-10 | Compatibility | Android 9 (API 28) and later; API 28 and latest emulators. |

## 8. Validation rules
| Field / input | Rule | Message (English draft, all 6 languages) |
|---|---|---|
| Mode | `fill` or `fit`; missing or unknown is `fill` | (none) |
| Border colour | Fixed opaque white; no user input in R1 | (none) |
| Fitted size | At least 1 px per side, at most W and H | (none; clamps) |
| Content share | Borders exist: notice and form-rule line. Under 25% [Assumption]: confirmation | Strings below |
| Enlargement | FEAT-002 FR-11 on the content scale | FEAT-002's existing strings |
| Target W, H, KB, format | Unchanged (FEAT-005, FEAT-002 FR-1, FEAT-004 FR-16) | Existing messages |

**New strings** (English proposals; final wording after the design pass; translated by `/l10n-translate`)
| Key | Proposed text |
|---|---|
| `fitModeGroupLabel` | "Image mode" |
| `fitModeFill` / `fitModeFillHint` | "Fill" / "Crops the edges so the picture is full." |
| `fitModeFit` / `fitModeFitHint` | "Fit" / "Keeps your whole image and adds white borders." |
| `fitBordersSides` | "White borders will be added at the sides. Your image fills {percent}% of the picture." |
| `fitBordersTopBottom` | "White borders will be added at the top and bottom. Your image fills {percent}% of the picture." |
| `fitFormRuleNote` | "Some forms do not allow borders or need a plain background. Check your form's rules." |
| `fitPresetBackgroundNote` | "This form has a background rule. Borders may not meet it." |
| `fitSmallConfirm` | "Your image will fill only {percent}% of the picture and may be hard to see. Continue anyway?" |
| `fitSameShape` | "Your image already has this shape, so Fill and Fit look the same." |
| `fitCropAreaLabel` | "Whole image shown in a {width} × {height} px picture, with white borders." |
| `fitModeSelectedFill` / `fitModeSelectedFit` | "Fill selected." / "Fit selected." |
| `noticeFitBorders` (result screen) | "White borders were added to keep your whole image." |
| Reused as is | FEAT-006 caveat line; FEAT-002 "Continue anyway" and enlargement strings |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Ratio equals the target (4000×3000 to 400×300) | No borders, no notice; "same shape" note; Fit buffer equals Fill at its initial crop (FR-13) |
| Ratio differs by a hair (1001×1000 to 300×300) | Zero borders after rounding; no notice (AC-7.2) |
| Portrait photo, landscape target | Borders at the sides; example AC-1.2 |
| Wide strip into a square (4000×300 to 300×300) | Image 300×23, share 8%, confirmation (AC-6.1) |
| Normal photo, extreme target (4:3 to 1000×10) | Image 13×10, share 1%, confirmation; frame follows FEAT-002 FR-4; output exactly 1000×10 |
| Tiny source (1×1 to 300×80) | Image 80×80, share 27%, enlargement above 2.0 needs confirmation (AC-6.2); output exactly W×H |
| Source smaller than target | Fit scale is never larger than Fill's for the same source, so enlargement is no worse; FEAT-002 notice applies (FR-22) |
| Source exactly the target size | No borders; identity within the pinned algorithm |
| EXIF orientation 5 to 8, mirrored values | Geometry uses oriented size; image upright; borders on the correct axis (FR-14, AC-1.4) |
| Manual rotate in Fit | Geometry and notices update live; Fill state restores only if rotation is unchanged, otherwise Fill starts from `CropMath.initial` for the new rotation (FR-4, AC-3.2) |
| Toggle Fill, Fit, Fill repeatedly | No state lost; one render only; double-tap on Continue debounced |
| Transparent PNG, Fit, PNG output | Image alpha kept, borders opaque white; checkerboard shows next to the white borders; `hasTransparency` counts content only |
| Transparent source, JPEG output | FEAT-004 flattens onto white with its notice; borders and flattened area are both white |
| Animated, HEIC, WebP, corrupt, over-large sources | FEAT-002 behaviour unchanged, including first frame and refusal codes |
| Large flat borders push a JPEG below the minimum KB | FEAT-004 FR-8 raises quality, then 4:4:4, then byte padding with its own notice; borders notice also shown (AC-8.2) |
| Fit PNG below the minimum KB | FEAT-004 returns `PNG_BELOW_MIN` as today; no new wording here; whether to suggest Fill is FEAT-015's call (OQ-9) |
| Fit makes the maximum KB easier to reach | Content is smaller, so fewer detailed pixels [Hypothesis]; measured in the FR-29 CI run, no behaviour change |
| Preset with a `background` note and Fit | Stronger line (FR-20); never blocked |
| Preset with a `dpi` or `content` note | Unchanged; Fit adds only its own lines |
| KB-only preset, user types W×H or taps "Use photo size" | Normal; if W×H equals the photo size the ratio matches and Fit shows no borders [Fact](docs/features/FEAT-005-manual-target/prd.md, FR-12) |
| Signature on yellowish paper, Fit | A visible seam between paper tone and pure white is possible. Cleanup that whitens paper (FEAT-020, Proposed) should run before Fit if both ship. No R1 action |
| Signature already tightly cropped, ratio differs | Fit keeps all ink; Fill may cut ink. Both stay user-chosen; default is Fill (OQ-2) |
| Face photo, Fit | Face is smaller and borders exist; generic line shown. The app cannot know the form's face-size rule (FEAT-029 is Later) |
| Rotation, split-screen, font 200%, language change | Mode and crop state preserved; no jump |
| App killed during crop | Mode lost with the crop state; Fill on restart (FR-2, FR-3) |
| Shared phone (operator) | Nothing stored, so the next customer starts in Fill |
| Back from result to crop | Mode and crop state restored for the same image (FR-3) |
| Memory pressure at a 24 MP target in Fit | `OUT_OF_MEMORY_HANDLED`, never a crash (FEAT-002 FR-6) |

## 10. Compliance & data privacy
- **Money / payments involved? PCI-DSS scope?** N/A: FEAT-008 changes how pixels are laid out inside a target size. It handles no card number, token, merchant credential or amount, and no money moves. A user could pick a photo of a payment card; like every image it is opaque bytes that ExactSize does not read, detect, store or send [Assumption: legal reading open, FEAT-007 OQ-10]. In-app purchases are Google Play Billing (FEAT-026), outside this feature.
- **Bangladesh Bank requirements that apply:** N/A: no payment instrument, wallet, PSP or PSO service, money movement or financial data, so no payment rule is engaged [Assumption](docs/product/vision.md, Compliance scope) [Hypothesis](docs/research/competitors.md, Market notes). Flag: if photos prepared here are used for financial onboarding (e-KYC), a financial institution's photo-quality rules could reject borders. This PRD makes no KYC suitability claim and no string may (FR-26); not researched, revisit if an operator or partner edition targets financial onboarding [Assumption].
- **Personal data collected, purpose, retention, consent:**
  - Photos and signatures are personal data; signatures are identity-sensitive, faces can be biometric-adjacent, and students include minors [Fact](docs/features/FEAT-002-crop-resize/prd.md, section 10). Purpose: the user's own resize.
  - **On-device only.** Nothing is uploaded, no network call, no new permission or dependency (FR-36, FEAT-016). Collected by ExactSize: none. Retention: none. The mode and border geometry live in memory for the current image (FR-3). Consent: none needed [Assumption: legal reading with FEAT-007 OQ-10].
  - **No logging.** Mode, content rect, share and percents stay out of logs, crash reports, analytics and counters (FR-34).
  - **Padding adds no metadata.** Borders are pixels. The output stays within the FEAT-018 allow-lists (FR-35). The FEAT-018 sentence about the saved file stays true only while those tests pass. Borders are never signalled through a PNG `bKGD` chunk, a JPEG comment or any tag.
  - **Temp files** follow FEAT-002 and FEAT-004: app-private cache only, deleted on success, cancel, failure and at start. The crop screen's recents-thumbnail protection on Android 13 and later covers the Fit view because it is the same screen [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-26).
- **Privacy and consumer-risk flags raised proactively**
  1. **Fit keeps everything in the photo.** Fill cuts away what is outside the frame; Fit exports it. A user who cropped out a bystander, a document or a house number may leave it in by choosing Fit. The Fit hint says "Keeps your whole image" (section 8).
  2. **False assurance.** White borders may violate a plain-background rule; FEAT-006 would still read "Meets". Mitigations: Fill default, notices on both screens, mandatory caveat, no compliance wording (FR-19, FR-24 to FR-26).
  3. **Shared phones.** Nothing persists, so a customer's Fit choice cannot leak to the next (FR-3).
  4. **Ads.** No ad view on screens that show photo pixels (crop, result) [Assumption: FEAT-025 decides placement, FEAT-016 FR-19a].
  5. **Telemetry.** A "Fit used" counter would be image-adjacent usage data; none is proposed in R1 (OQ-10).
  6. **Children.** Nothing is collected from under-13 users.
- **Play Data safety [Hypothesis, verify before release]:** no change; nothing leaves the device.
- **Test data:** synthetic images and `[PLACEHOLDER]` values only (for example `[FORM_NAME]`); never real people's photos, signatures or cards.

## 11. Dependencies
- **FEAT-002 (Implemented, hard):** FEAT-008 extends its crop screen and render. Its PRD needs a change (version bump, Under Discussion until re-approved): section 1 "fill only"; FR-7 (decode reduction on fw×fh), FR-11 (content scale), FR-19 (flags `mode`, `contentRect`, `contentShare`), FR-24 (no logging of the new values); the scope table row "Fill vs fit modes: FEAT-008".
- **FEAT-004 (Implemented):** no logic change. One new notice enum value and text for the borders, or the flow carries the flag to the result screen (Stage 6 decides the wiring). FR-1 there stays true: it receives pixels already at W×H.
- **FEAT-006 (Implemented):** change request for FR-23 (outline outside the image), FR-24 (notice, caveat from Should to required when borders exist). Its FR-13 "no overlay on the image" is kept; its FR-18 ("no wording of its own") needs the notice routed through the FEAT-004 notice path.
- **FEAT-005, FEAT-011 (Implemented):** no change to `TargetSpec` or preset data. FR-20 reads the applied-preset reference kept in session state.
- **FEAT-007 (Implemented):** no change; bytes and name pattern as today.
- **FEAT-016:** offline matrix row, banned-claim test extension, no new dependency. **FEAT-018:** Fit rows in the matrix. **FEAT-019:** about 12 strings in 6 languages.
- **FEAT-015 (Proposed):** may suggest Fill when a Fit PNG cannot reach the minimum KB (OQ-9). **FEAT-020 and FEAT-021 (Proposed):** cleanup should precede Fit. **FEAT-028 and FEAT-029 (Later):** the real answer to "make the background the required colour" and to content checks.
- **FEAT-027 (Proposed):** must not count the mode (FR-34).
- **UI design:** FR-37.
- **Effort:** the roadmap says 0.4 pw. This PRD estimates about 1.2 pw [Assumption]: geometry, compose and tests 2.0 d; crop-screen Fit view and control with the design pass 1.5 d; notices, warnings and confirmation 0.5 d; FEAT-006 changes 0.75 d; strings in 6 languages and review 0.5 d; FEAT-018 rows and the CI run in both modes 0.5 d (5.75 d). Range 0.8 to 1.8 pw. At 1.2 pw the RICE is 4000 × 1 × 80% ÷ 1.2 = 2667, against 8000. R1 would grow from 25.8 to about 26.6 pw. The roadmap is not edited here.
- **Stage 6:** where the mode state lives; how the notice reaches the result screen; composing into the canvas without a second W×H buffer; pad exactness after JPEG (NFR-3); each [Assumption] number.

## 12. Open questions
Each has a recommended default; the default applies if the Product Owner does not answer. Product Owner approved 1.0 on 2026-12-01 without answering, so every recommendation below is the decision (OQ-1 white only; OQ-2 Fill everywhere; OQ-3 re-estimate at Stage 6 and move out of R1 if above 1.0 pw; OQ-4 option A).
- [x] **OQ-1 (blocking for design) Border colour and picker.** Options: (A) white only, fixed; (B) a few swatches, such as white, light grey, black; (C) free colour picker. **Recommendation: A.** Reasons: white matches the "plain white or light" rule that most forms state [Assumption] and FEAT-004's flatten-to-white precedent; every extra swatch implies the app knows what a form accepts; B and C add colour names in 6 languages, a picker to make accessible and more false-assurance risk; the real fix for "required colour" is FEAT-028. B or C would add a colour placeholder to every border string, retranslation, and about 0.3 to 0.5 pw [Assumption]. Transparent borders are not proposed: portals may show transparency as black [Hypothesis].
- [x] **OQ-2 Default mode.** Options: Fill for everything; or Fit by default for signature presets. **Recommendation: Fill for everything.** Reason: one predictable rule, identical to today, and the crop screen shows what is cut. Fit may suit signatures better [Hypothesis]; revisit after the closed test.
- [x] **OQ-3 (blocking for scheduling) Effort and placement.** The roadmap's 0.4 pw looks too low (section 11: about 1.2 pw). **Recommendation:** re-estimate at Stage 6; if it stays above 1.0 pw, move FEAT-008 from R1 to the first update after launch. Reason: it is a Should, the roadmap cut order drops Should items after Could items, and it adds the form-rule risk that closed-test feedback should inform. Alternative: keep in R1 and accept about 26.6 pw.
- [x] **OQ-4 Spec-check honesty.** Options: (A) three rows plus a notice and a mandatory caveat; (B) a fourth "Borders" row; (C) change the headline when borders exist. **Recommendation: A.** The rows stay equal to the spec's fields (FEAT-006 FR-3), and the headline stays true.
- [x] **OQ-5 Small-content rule.** Confirmation under 25% share [Assumption] versus a hard block versus no gate. **Recommendation:** confirm, never block; tune the number in the closed test.
- [x] **OQ-6 Fit controls.** R1 Fit is centred and whole-image only. Alternatives: zoom or pan in Fit; top or bottom alignment; trim before fit (FEAT-021 territory). **Recommendation:** none in R1; collect requests.
- [x] **OQ-7 Mode memory.** Per image in memory (proposed) versus remembering the last choice across sessions. **Recommendation: per image.** Stored choices leak from a signature to the next photo and add stored state.
- [x] **OQ-8 Names.** "Fill" and "Fit" with hints (proposed) versus "Crop to fill" and "Keep whole image". **Recommendation:** decide in the design pass; keep the glossary for the reviewer either way (FR-33). Highest translation-risk strings of this feature.
- [x] **OQ-9 Failure hints.** Should FEAT-015 suggest the other mode when `PNG_BELOW_MIN` or `TOO_DEGRADED` occurs? **Recommendation:** decide in FEAT-015; nothing here.
- [x] **OQ-10 Measuring demand.** No mode counter in R1 (FEAT-027 is not in the MVP). **Recommendation:** validate the 40% Reach by closed-test interviews; if FEAT-027 ships as local-only or opt-in, decide then.
- [x] **OQ-11 Preset background warning (FR-20, Should).** Needs the crop step to read the applied preset. **Recommendation:** keep as Should; cut first if effort grows, since the generic line (FR-19) already covers it.
- [x] **OQ-12 Copy review.** The form-rule lines are consumer-protection wording. **Recommendation:** Product Owner reads them in the design pass, with legal advice [PLACEHOLDER: counsel] if any store text mentions borders.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve); open questions closed with their recommended defaults |
| 1.1 | 2026-12-01 | Clarification (FEAT-008-TECH section 12), OQ-T5: AC-3.2 and the section 9 rotate row state that Fill starts from `CropMath.initial` for the new rotation. No behaviour change. Under Discussion until re-approved |
| 1.1 | 2026-12-01 | Re-approved by Product Owner |
| 1.2 | 2026-12-04 | Gate G-N3 (tech OQ-T3): NFR-3 JPEG distance 8 px → 15 px (7 px in 4:4:4), the T06 measurement at q 40 and 100. Borders stay exactly 255 in the buffer and in PNG. No behaviour change |
| 1.2 | 2026-12-04 | Approved by Product Owner |
