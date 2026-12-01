---
id: FEAT-008-TECH
title: Fill vs fit modes — Technical Plan
status: Approved
version: 1.0
updated: 2026-12-01
links: [FEAT-008, FEAT-002, FEAT-004, FEAT-006, FEAT-011, FEAT-016, FEAT-018, FEAT-019, ADR-001, ADR-003, ADR-004, ADR-005]
---

# FEAT-008 — Technical Plan

## 1. Summary
Fit is a small extension of FEAT-002's pipeline. It adds no package, no new native function, no new screen and no ADR.
- **Geometry:** a new pure-Dart `FitMath.layout(sw, sh, Target)` uses integer arithmetic for FR-6 and FR-7. It returns the content rect, the border axis, the share and the whole percent.
- **State:** the mode lives in the existing `CropSession` (Riverpod `cropControllerProvider`, memory only), next to a saved copy of the Fill crop.
- **Render:** `CropRenderer` allocates the same single W×H buffer as today and fills it with 255. It then resamples once, straight into the content sub-rectangle, using an output stride. That needs one extra argument on `es_resample`, which Fill leaves at its default, so Fill bytes do not change. Orientation and alpha scan run as today.
- **Result screen:** the borders notice travels as a new FEAT-004 `Notice.bordersAdded`. FEAT-006 already renders every notice through `OutcomeMessages.notice`, so the result screen needs no new wiring. `OutcomeLog` must filter that value out so the mode never reaches a log.

## 2. Architecture impact
- **Changed (crop domain):** new `fit_math.dart`. `CropSession` gains `mode` and `savedFill`.
- **Changed (crop data):** `RenderRequest.mode`; Fit branch in `CropRenderer._render` (about 25 lines).
- **Changed (es_codec):** `es_resample` gets `out_stride`, the Dart `resample` gets `{int? outStride}`, and the bindings are regenerated. No new C function.
- **Changed (compression domain):** `PixelBuffer` gains `mode`, `contentRect` and `contentShare`. `FitMode` is declared next to it, because crop already imports this file and compression must not import crop. `Notice` gains `bordersAdded`.
- **Changed (compression data):** `CompressionService` adds the notice on success; `OutcomeLog` drops it.
- **Changed (crop presentation):** a Fit paint path in `CropCanvas` and `CropPrint`; a mode control, notices and a combined confirmation in `CropScreen`.
- **Changed (FEAT-006 code, one constant):** the result preview hairline, `Booth.text` alpha from 0.3 to 0.5 (section 7, R12).
- **Changed (FEAT-011 code, Should):** `_applied` moves from `preset_row.dart` to a shared domain function, so the crop step can read the `background` note (FR-20).
- **Tests:** `metadata_matrix.dart` gets Fit rows; `preset_fixture_run.dart` runs both modes; new host tests (section 8).

```mermaid
flowchart LR
  CS[CropScreen + mode control] --> CC[CropController / CropSession mode, savedFill]
  CC --> FM[FitMath.layout pure]
  CS -->|RenderRequest mode| R[CropRenderer]
  R -->|prefill 255, resample into sub-rect via outStride| C[es_codec es_resample]
  R --> PB[PixelBuffer + mode, contentRect, contentShare]
  PB --> SVC[CompressionService: + Notice.bordersAdded]
  SVC --> RS[ResultScreen / SpecCheckView: existing notice loop]
  SVC -. filtered .-> LOG[OutcomeLog]
```

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `FitMode { fill, fit }` | domain (compression `pixel_buffer.dart`) | Mode enum shared by crop and the hand-off. Unknown or missing means `fill` | New |
| `FitLayout`, `FitMath.layout(int sw, int sh, Target t)` | domain (crop) | FR-6 and FR-7 integer geometry: `x, y, w, h`, `hasBorders`, `axis` (`sides` / `topBottom` / null), `share`, `percent` (1–99, only when there are borders), `small` (`4·w·h < W·H`). `toString` redacted | New |
| `CropSession` | state | Adds `mode` (default `fill`) and `savedFill` (`CropState?`). Mode-aware getters: `cropRect` (Fit: the whole oriented image), `upscaleFactor` (Fit: `min(W/sw, H/sh)`, FR-22), `fit` (`FitLayout?`) | Changed |
| `CropController` | state | `setMode(FitMode)`; rotation in Fit; `start()` keeps the mode for the same image (section 5); in Fit, move, zoom, centre and reset do nothing; `ModeAnnouncement` and `BordersAnnouncement` | Changed |
| `CropRenderer` | data | Fit branch (pipeline below); sets `mode`, `contentRect`, `contentShare` and the content `upscaleFactor` | Changed |
| `es_resample` / `resample` | native | `out_stride` argument; `null` keeps `out_w*4`, which is Fill's path | Changed (1 argument) |
| `PixelBuffer` / `NativePixelBuffer` | domain / data | `mode`, `contentRect` (output space, null in Fill), `contentShare` (1.0 in Fill), `hasBorders` | Changed (additive) |
| `Notice.bordersAdded`, `OutcomeMessages.notice` | domain / presentation | New value and text `noticeFitBorders` | Changed |
| `CompressionService` | data | Reads `request.pixels.hasBorders` before `run` (the runner frees the pixels) and adds the notice to the success notices only | Changed (about 2 lines) |
| `OutcomeLog` | data | Drops `bordersAdded` from `notices=` (FR-34) | Changed (1 line) |
| `CropCanvas`, `_CropPainter`, `CropPrint` | UI | With `fit != null`: white frame, then the whole image painted into the on-screen content rect by the existing `paintPhoto` (target `Target(sw, sh)`, crop = whole image). Same dim and two-tone outline. No corner marks, gestures or handle semantics | Changed |
| `CropScreen` / `_Panel` | UI | Mode control (Material 3 two-segment control, final form decided in the design pass); Fit notices in the existing live region; tools hidden in Fit; one combined confirmation (FR-21). **impeccable lean pass first** (section 13) | Changed |
| `appliedSpec(...)` (moved from `preset_row.dart`) | domain (presets) | The applied spec while its five values still match. `openCropStep` passes `backgroundRule: bool` into `CropScreen` | Changed (Should) |
| ARB | l10n | 15 keys (PRD section 8) | Changed |

**Render pipeline, Fit branch** (FEAT-002-TECH steps; Fill runs exactly as today)
1. Same as today. The renderer also asserts that `cropRect` is the whole oriented image when `mode == fit`; otherwise `INTERNAL_ERROR`.
2. `d4` as today; `raw` = the whole raw image. `L = FitMath.layout(sw, sh, target)`. The content rect in raw output axes is `d4.mapRectToRaw(L.rect, rw, rh)`.
3. `sample = CropMath.sampleSize(rect, Target(L.w, L.h))`. This is FR-10: FEAT-002 FR-7 applied with fw×fh.
4. `MemoryPreflight` unchanged (same raw rect, output `rw·rh·4`).
5. Region decode unchanged.
6. `first = alloc(rw·rh·4)`, then `first.asTypedList(n).fillRange(0, n, 255)`. Then `resample(src, …, first + (cy·rw + cx)·4, cw, ch, outStride: rw·4)`. That is still one resample (ADR-005) and still one W×H buffer, so no second full buffer is needed for the compose (NFR-2). Shortcut: the fill runs in Dart; if it takes more than 100 ms at 24 MP, it moves to a `memset` in `es_codec`.
7. Orient as today. White is invariant under D4.
8. `finishAlpha` as today. Border alpha is 255, so `hasTransparency` counts only content pixels (FR-11).
9. FR-16 assert as today. Then set `mode = fit`, `contentRect = L.rect`, `contentShare = L.share`, `upscaleFactor = min(W/sw, H/sh)`.

When `L` has no borders (`w == W && h == H`), steps 2–9 reduce to the Fill call on the whole image. For an exactly equal ratio, Fill's initial crop is also the whole image, so the two buffers are equal (FR-13).

## 4. API contracts
In-process only. No network endpoint, channel or JNI binding is added.
```
enum FitMode { fill, fit }                                   // compression/domain/pixel_buffer.dart
enum BorderAxis { sides, topBottom }

final class FitLayout { int x, y, w, h; Target target;      // output space, physical (not mirrored in RTL)
  bool get hasBorders; BorderAxis? get axis; double get share; int get percent; bool get small; }

FitLayout FitMath.layout(int sw, int sh, Target t)           // pure, integer:
  if W·sh <= H·sw: w = W, h = clamp((2·sh·W + sw) ~/ (2·sw), 1, H)   // round half up
  else:            h = H, w = clamp((2·sw·H + sh) ~/ (2·sh), 1, W)
  x = (W − w) ~/ 2;  y = (H − h) ~/ 2                                 // odd pixel right / bottom
  percent = clamp((200·w·h + W·H) ~/ (2·W·H), 1, 99)                  // shown only if hasBorders
  small = hasBorders && 4·w·h < W·H                                   // FR-21, 25 % [Assumption]

RenderRequest { …existing…; FitMode mode = FitMode.fill }

PixelBuffer (ADR-003, additive):
  FitMode get mode;                                   // fill when not from a crop
  ({int x, int y, int w, int h})? get contentRect;   // null in Fill
  double get contentShare;                            // 1.0 in Fill
  bool get hasBorders;                                // contentRect != null && (w != width || h != height)

int es_resample(const uint8_t* in, int in_w, int in_h, int in_stride,
                uint8_t* out, int out_w, int out_h, int out_stride,   // new; must be >= out_w*4
                int alpha, int filter)

enum Notice { narrowRange, paddingAdded, transparencyFlattened, bordersAdded }
```
The worked examples in PRD AC-1.1, 1.2, 6.1, 6.2, 6.3 and 7.2 all give the stated sizes, offsets and percents with these formulas [Fact: arithmetic]. For example, 4000×300 into 300×300 gives 300×23 at y = 138 and 8 %; 2×100 gives 6×300 at x = 147, 2 %, enlargement 3.0. Overflow is impossible: the largest product is 200·24 MP ≈ 4.8·10⁹, which fits a 64-bit int.

**ADR-003 consistency.** ADR-003's decision (native buffer, ownership transfer) is unchanged. Its field list gains three fields, all additive. The domain layer still carries no path, name or EXIF, so no superseding ADR is needed (OQ-T6).

## 5. Data model
Memory only, for the current image. Nothing is persisted, and there are no files and no migration.
| Event | `mode` | Fill crop |
|---|---|---|
| New image (`start` with a different `info`), start over (`end()`), app restart | `fill` | Initial crop |
| Same image, same target (back from compression or result) | Kept | Kept (FEAT-002 AC-8.4) |
| Same image, new W×H (AC-2.4) | Kept; geometry recomputed | Initial crop, as FEAT-002 does today |
| Fill → Fit | `fit`; `savedFill = crop` | Kept in `savedFill` |
| Rotate in Fit | `fit` | `crop = CropMath.initial(info, t, quarterTurns: new)` |
| Fit → Fill | `fill` | `savedFill` if its `quarterTurns` equals the current one (FR-4), else the initial crop for the new rotation (AC-3.2, OQ-T5) |
| Rotation, font, locale, split-screen, background | Kept (the provider is kept alive; `configChanges` handled by `MainActivity`) | Kept |
| Process death | Lost; Fill on restart (FR-3) | Lost |

`TargetSpec`, `PresetSpec` and settings gain no field (FR-3, FR-5).

## 6. Integrations
None new. The plan uses the existing `es_codec` (`stb_image_resize2`, ADR-005), the platform decoders (ADR-004) and `package:image` (test-only, already used). No SDK, no network, no new permission, no new package or Gradle dependency (FR-36). No data leaves the device.

## 7. Security & privacy
- **PCI-DSS / Bangladesh Bank:** N/A. FEAT-008 lays out pixels; there is no card data, token, credential or money. A photo of a card is opaque bytes that is never read, detected or logged. No secret exists; any future value would be `[PLACEHOLDER]` and kept server-side or in secure storage, never in the bundle. Flag (PRD section 10): if an operator or partner edition targets e-KYC, borders may break a financial institution's photo rules. No string claims KYC suitability (FR-26).
- **On-device:** everything runs in process; airplane-mode row "Crop with Fit" is added to the FEAT-016 offline matrix (FR-36).
- **No logging (FR-34):** `FitLayout`, `CropSession` additions and `PixelBuffer` fields are never logged. `OutcomeLog` filters `bordersAdded`. `CropOutcomeLog` is unchanged (codes only). `FitLayout.toString()` is redacted. A test captures the log sink for a Fit run and asserts no mode, border, percent or rect text.
- **No metadata (FR-35):** borders exist only as pixels; no PNG `bKGD`, JPEG COM or tag. FEAT-004 encoders are unchanged. The FEAT-018 allow-list and canary checks run on Fit rows (section 8).
- **Fit keeps the whole photo:** bystanders or documents the user would have cropped stay in the file. The Fit hint "Keeps your whole image" is the mitigation (PRD flag 1).
- **False assurance:** Fill is the default; notices appear on both screens; the caveat is always shown (it already is [Fact](spec_check_view.dart line 59)); banned-claim tests cover the new keys.
- **Recents:** the Fit view is the same crop route, so `RecentsGuard` covers it (API 33+).
- **Test data:** synthetic images only; any form name in fixtures is `[FORM_NAME]`.
- **Result-screen outline (FR-23, NFR-4):** the result preview already has a hairline border outside the image [Fact](spec_check_view.dart line 208), so no overlay touches the pixels (FEAT-006 FR-13). Its colour `Booth.text` at alpha 0.3 on `Booth.plate` gives about 2.4:1, which is under the 3:1 non-text minimum. Alpha 0.5 gives about 4.5:1 [Fact: arithmetic, WCAG relative luminance]. White borders against the dark plate are about 15:1 [Fact: arithmetic, approximate].

## 8. Requirement coverage
| Req | Design element | Verification |
|---|---|---|
| FR-1 | `FitMode` has two values; two-segment control; no stretch path anywhere | Widget test: exactly 2 options; grep: no non-uniform scale call |
| FR-2 | `CropSession` default `fill`; `start()` with a new `info` resets; Fill uses the unchanged renderer path with `outStride` null | Controller tests (new pick, `end()`); **Fill regression gate:** SHA-256 of Fill renders for the existing golden and orientation fixtures, recorded before the `es_resample` change, must stay equal (host goldens and emulator) |
| FR-3 | Mode only in `CropSession` (memory); no field in `TargetSpec`, presets or settings; log filter | Controller test for back, target change, rotation and locale; privacy grep: no `shared_preferences` or file write in `lib/features/crop/`; log-sink test |
| FR-4 | `savedFill` restored when the rotation is unchanged; rotation shared | Reducer test: drag and zoom, Fit, Fill gives an equal `CropState` (AC-3.1) |
| FR-5 | The mode is not in `TargetSpec`; `PresetRow` matching untouched | Widget test: toggling keeps "<form> · <kind>" and five values (AC-2.5) |
| FR-6 | `FitMath.layout` integer formulas | Table test: AC examples, 1×1, 1:10000 and 10000:1, equal ratio, 1001×1000 |
| FR-7 | Floor offsets; physical coordinates | Table test, odd leftovers on both axes; RTL golden with the same pixel positions |
| FR-8 | `cropRect` = whole oriented image in Fit; resample to `w×h` | Renderer test: aspect error ≤ 0.5 px; edge pixels of a marked source appear in the output |
| FR-9 | Prefill 255; resample writes only the sub-rect | Host test: every border byte == 255 before encoding (also proves stb stays inside the stride, R1) |
| FR-10 | Fit pipeline steps 3 and 6; one `resample`; the preview is type-separated | Renderer test: sample computed on fw×fh; one call (counter in debug) |
| FR-11 | Same `PixelBuffer`, W×H, 3/4 channels; `finishAlpha` on the composed buffer; new fields | Shape assert; transparent PNG in Fit gives `hasTransparency` true, opaque source gives 3 channels |
| FR-12 | Pure `FitMath`; fixed pipeline | Render twice, SHA equal (emulator) |
| FR-13 | `hasBorders` false: no notice, no rule line, `fitSameShape`; equal-ratio buffer equals Fill initial | AC-7.1 SHA comparison; AC-7.2 no border pixel |
| FR-14 | `CropMath.orientedSize` (EXIF ∘ turns) feeds `FitMath`; `d4.mapRectToRaw` for the content rect | 8 orientations × landscape and portrait targets: borders on the right axis, image upright (AC-1.4) |
| FR-15 | `STBIR_RGBA` unchanged; borders A = 255; FEAT-004 flatten unchanged | Transparent PNG to PNG keeps alpha; to JPEG flattens to white |
| FR-16 | `CropCanvas` Fit paint: white frame, whole image in the content rect, `CropFrameLayout` and two-tone outline unchanged | Goldens (light and dark photo, extreme ratio); live update on toggle, rotate, target change |
| FR-17 | Fit hides tool groups, Centre and Reset (OQ-T1); no gesture callbacks; no custom semantics actions or handle nodes | Widget and semantics test |
| FR-18 | `fitBordersSides` / `fitBordersTopBottom` with `percent`, in the `_Panel` live region; `BordersAnnouncement` on change | Widget test; announcement captured once per change |
| FR-19 | `fitFormRuleNote` when `hasBorders` | Shown in Fit with borders only (AC-5.1, AC-5.3) |
| FR-20 (Should) | `appliedSpec` + `BackgroundNote` gives `backgroundRule`; `fitPresetBackgroundNote` replaces FR-19's line | Widget test with fixture Test Form carrying `background` (AC-5.2) |
| FR-21 | `_continue` collects reasons (`small`, upscale level strong); one dialog, one "Continue anyway"; `_busy` debounce | Dialog test for each reason and for both (AC-6.1, AC-6.2) |
| FR-22 | `CropSession.upscaleFactor` mode-aware; existing notice and threshold | AC-6.2 shows 3.0× |
| FR-23 | Result preview shows the decoded file (FEAT-006 unchanged); hairline outside the bounds, alpha 0.5 | Golden of a Fit result; contrast assertion |
| FR-24 | `Notice.bordersAdded` shown by the existing `SpecCheckView` loop before the panel; caveat already unconditional | Widget test: notice and caveat before `ExportPanel` |
| FR-25 | `checkSpec` untouched; Fit W×H gives "Meets"; headline unchanged | Existing FEAT-006 tests plus one Fit fixture (AC-4.3) |
| FR-26 | New keys added to the banned-claim tests (`privacy_copy_test`, `preset_copy_test` pattern) | Test over all 6 ARBs (en words, AC-10.2) |
| FR-27 | FEAT-004 receives a normal buffer; FEAT-007 untouched; name pattern unchanged | Existing FEAT-004 and FEAT-007 suites; name test (AC-8.3) |
| FR-28 | Separate enum values and texts; `noticeFitBorders` has no word "padding" | Test: padded Fit JPEG shows both notices (AC-8.2) |
| FR-29 (Should) | `preset_fixture_run.dart` loops `FitMode.values`, prints `FR-20 <form> <kind> <mode> -> <outcome>` | CI API 28 job (OQ-T2 decides gating) |
| FR-30 | Segmented control: text labels, hints, 48 dp, selected state; `ModeAnnouncement` | `androidTapTargetGuideline`, semantics test (AC-9.1, AC-9.2) |
| FR-31 | Canvas label in Fit: `fitCropAreaLabel(W, H)` with borders, `fitSameShape` without | Semantics test |
| FR-32 | ARB keys with `@` descriptions, ICU placeholders, LRI/FSI isolates in code, physical axis words | All-locale test; `/l10n-translate` |
| FR-33 (Should) | Glossary in the `/l10n-translate` reviewer brief | `docs/l10n/ai-review-log.md` entry |
| FR-34 | Log filter; redacted `toString`; no counter | Log-sink test; privacy grep |
| FR-35 | Pixels only; FEAT-018 matrix Fit rows | `metadata_matrix` rows (below) |
| FR-36 | No new dependency, call or permission; offline matrix row | Import-ban test; `pubspec.lock` and Gradle diff empty; airplane row |
| FR-37 | Design gate before UI work | Section 13 |
| NFR-1 | Toggle = repaint of the same preview texture, no decode or render; render cost ≤ Fill (smaller output region) | Profile trace on the 2 GB emulator, for information [Hypothesis: one frame] |
| NFR-2 | One W×H buffer, prefilled; no fw×fh temp; peak `max(region + out, 2·out)` as in FEAT-002 | 24 MP Fit target on the 2 GB emulator: no crash, `IMAGE_TOO_LARGE` or success [Hypothesis: within 350 MB] |
| NFR-3 | Exact 255 in the buffer; JPEG check below | Host `fit_pad_exactness_test` and emulator rows |
| NFR-4 | FR-30, FR-31; 200 % reflow; outline 4.5:1; icon plus text | a11y widget test at 360×640 in en, ar, hi |
| NFR-5 | No network | Airplane row |
| NFR-6 | 6 locales, "AI-reviewed only" | `/l10n-translate` log |
| NFR-7 | Section 7 | Privacy tests above |
| NFR-8 | `FitMath` table tests; golden determinism; pad-exactness; synthetic images only | Host tests |
| NFR-9 | Clamps ≥ 1; 64-bit products; `_busy` debounce; rapid-toggle test | Ratio sweep 1:10000 to 10000:1 in `FitMath`; widget test with 20 toggles and double-tap |
| NFR-10 | No API-specific code | API 28 CI and API 36.1 local |

**NFR-3 plan (pad exactness after JPEG).** A host test (`flutter test`; TurboJPEG already loads on the host [Fact](FEAT-018-TECH section 7)) builds Fit buffers natively: prefill, then `resample` of synthetic worst-case content (saturated colour noise, a hard red/black edge) into content rects whose edges do not sit on 8- or 16-px boundaries, with borders on each axis. It encodes them with `TurboJpegEncoder` at `qFloor` = 40 [Fact](size_search.dart line 10) and at 100, in 4:2:0 (config A) and 4:4:4, and decodes with `package:image`. It asserts:
1. buffer border bytes == 255;
2. a PNG round trip is exact;
3. every border pixel at Chebyshev distance ≥ 8 from the content rect is ≥ 250 per channel.

It also prints the smallest distance at which (3) holds. The emulator Fit rows repeat (3) on real device output. If 4:2:0 chroma bleeds past 8 px (R2), only the PRD number changes (OQ-T3).

**FEAT-018 matrix rows (FR-35).** `metadata_matrix.dart`: `output()` gains a `mode` parameter. New rows:
- `fit:<name>:<fmt>` for the 4 file sources × JPEG and PNG at a target whose ratio differs from the source [Assumption: the fixtures are not 2:3]. Each row passes `expectClean`, asserts `hasBorders`, and runs the NFR-3 check.
- `fit-orient:orient_6_exif.jpg` and `orient_8` × 2 formats. Each asserts side borders on a landscape target and an upright image (AC-1.4).

The minimum row count rises from 32 to 44. The rows run in CI on API 28 through the existing `crop_data_matrix` step, so `ci.yml` does not change.

**Dual-mode preset run (FR-29).** `preset_fixture_run.dart` `run()` loops over both modes. In Fit it passes `cropRect` = whole image and `mode: fit`. The existing `engineReview` gate applies to both modes (OQ-T2). The planted-unreachable test still reports exactly one spec (dedupe by spec). CI time for this step roughly doubles [Assumption: still well within the job budget].

## 9. Risks
| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | stb writes outside `out_w·4` within a row when given a wider stride, smearing into borders [Hypothesis: it does not] | Low | High (FR-9) | Host test: all border bytes == 255 after resample, for both alpha layouts and all filters |
| R2 | JPEG 4:2:0 chroma blocks span 16 px, so colour ringing may reach up to 15 px into the borders and fail NFR-3's "8 px" | Medium | Low (number, not product) | Test measures the real distance; OQ-T3 adjusts the PRD number. Forcing 4:4:4 for Fit is rejected (changes FEAT-004's search and KB) |
| R3 | Fill regression from the `es_resample` signature change | Low | High (FR-2) | SHA gate recorded before the change; Fill passes `outStride: null` |
| R4 | Content rect mapped to raw axes lands on the wrong side under mirrored EXIF 2/4/5/7 with an odd leftover | Medium | Medium | Map with the same `d4` used for orient; table test over 8 orientations × odd leftovers, asserting final oriented offsets |
| R5 | `Notice.bordersAdded` leaks the mode into `OutcomeLog` or a future telemetry path | Medium without the filter | Medium (FR-34) | Filter plus log-sink test; FEAT-027 must keep the filter |
| R6 | `PixelBuffer` is an interface: test fakes that implement it break [Assumption: some exist] | High | Low | Add the getters to fakes in the same PR |
| R7 | Users read "Fit" as "fits the form"; AI-only translations blur Fill and Fit | Medium | Medium | Hints, glossary (FR-33), design-pass wording (PRD OQ-8), notices on both screens |
| R8 | Fit decodes the whole image, so peak memory can exceed Fill's crop decode for big sources at large targets | Low | Medium | Existing preflight with the whole raw rect gives `IMAGE_TOO_LARGE`; 24 MP Fit test on the 2 GB emulator |
| R9 | Large flat borders make PNG `PNG_BELOW_MIN` and JPEG padding more frequent | Medium | Low | Existing messages and notices; FR-29 run reports it; a "try Fill" hint is FEAT-015's call |
| R10 | Dart `fillRange` over 96 MB is slow at 24 MP [Hypothesis: 50–150 ms] | Low | Low | Measure; fall back to `memset` in `es_codec` |
| R11 | AC-3.2's "[Assumption: matches FEAT-002 rotate behaviour]" differs from the plan (initial crop, not the rotate reducer) | Certain (text) | Low | OQ-T5 |
| R12 | Result outline contrast is 2.4:1 today (below 3:1) | Certain | Low | Alpha 0.5 (about 4.5:1); also improves Fill; re-record the result goldens |
| R13 | Effort overrun (history: 2–3× first estimates) | Medium | Medium | Cut FR-20 and FR-29 (Shoulds) first; R1 placement per PRD OQ-3 |

## 10. Decisions
- **ADRs relied on, unchanged:** ADR-001 (Flutter, Riverpod), ADR-003 (native buffer, ownership; fields added additively), ADR-004 (decode path, D4), ADR-005 (stb, Catmull-Rom, one resample; still one call, now into a sub-rect).
- **No new ADR.** Every choice can be undone inside the feature: a pure function, a session field, one extra C argument with a backward-compatible default, an enum value, and test loops. Nothing touches framework, storage, auth, payments or dependencies. ADR-008 stays unused.
- **Mode state:** `CropSession` in the existing keep-alive `cropControllerProvider`. Not a separate provider, because the mode must die with the crop session (`end()`) and reset on a new `info`, both of which the controller already does.
- **Compose:** prefill plus a strided resample into the one W×H buffer. Main alternative: resample to a temporary fw×fh buffer, then copy rows into the white canvas. That needs no C change, but it costs one extra content-size buffer and a copy. It is the fallback if R1 fails.
- **Notice path:** `Notice.bordersAdded` set by `CompressionService` from the buffer. Main alternative: `app_flow` passes a `bordersAdded` flag to `ResultScreen` and `SpecCheckView`. That leaves FEAT-004 untouched and needs no log filter, but FEAT-006 would gain wording of its own (against its FR-18), two constructors change, and FEAT-007's result tests need edits. Rejected.
- **[Assumption] numbers:** 25 % share threshold kept as a named constant (`FitMath.smallShare`); 300 ms toggle met by repaint only; 8 px NFR-3 distance measured (OQ-T3).
- **Effort re-estimate** [Assumption for each line]:

  | Work | Days |
  |---|---|
  | `FitMath` + table tests | 0.5 |
  | Renderer Fit branch, `es_resample` stride + bindings, `PixelBuffer` fields, Fill SHA gate, pad-exactness and determinism tests | 1.0 |
  | Controller: mode, `savedFill`, rotate, `start`, announcements + tests | 0.5 |
  | Crop screen Fit view, control, notices, combined dialog, a11y, with the impeccable lean pass | 1.5 |
  | Notice path (`Notice`, messages, service, log filter), outline alpha, goldens | 0.5 |
  | FR-20 background line (Should) | 0.25 |
  | 15 strings, 5 translations, review with glossary | 0.5 |
  | FEAT-018 Fit rows, dual-mode preset run, offline row, banned-claim extension | 0.5 |
  | Emulator memory check (24 MP Fit), API 28 CI pass | 0.25 |
  | **Total** | **5.5 d ≈ 1.1 pw** (range 0.9–1.5) |

  The roadmap figure is 0.4 pw and the PRD estimated about 1.2. Cutting both Shoulds (FR-20, FR-29) saves about 0.15 pw, which is still above 1.0. **Per PRD OQ-3 (decided default), FEAT-008 moves out of R1 to the first update after launch** unless the Product Owner accepts about 26.5 pw for R1. The roadmap is not edited here.

## 11. Deliberately left out
- A separate mode provider, a persisted mode, or a mode in presets (FR-3, OQ-7).
- Border colours other than white, transparent borders, alignment, zoom or pan in Fit (PRD OQ-1, OQ-6).
- A new C compose function, a second buffer, or forcing 4:4:4 JPEG for Fit.
- A fourth check row or a changed headline (PRD OQ-4 option A).
- Any counter of mode use (OQ-10).
- Changing FEAT-002's rotate reducer for Fill.

## 12. Open questions (proposals for the Product Owner)
Product Owner approved 1.0 on 2026-12-01 without answering, so each proposal below is the decision.
- [x] **OQ-T1 Reset in Fit.** FR-17 does not list Reset. Proposed: hide it in Fit, because the only thing left to reset is rotation, which the rotate buttons undo.
- [x] **OQ-T2 Dual-mode CI gate.** Proposed: a Fit failure fails CI like a Fill failure, and one `engineReview` per spec covers both modes. Alternative: Fit failures only print (report, not block).
- [x] **OQ-T3 NFR-3 distance.** If the test shows 4:2:0 bleed beyond 8 px, proposed: change the PRD number to the measured distance (for example 16 px), with no code change.
- [x] **OQ-T4 Effort and placement.** 1.1 pw is above 1.0, so the OQ-3 default moves FEAT-008 out of R1. Confirm in the roadmap update.
- [x] **OQ-T5 AC-3.2 rotation.** Proposed: rotating in Fit and returning to Fill gives `CropMath.initial` for the new rotation, which is the same result as FEAT-002's rotate reducer at full cover. Needs a PRD clarification line replacing the [Assumption].
- [x] **OQ-T6 ADR-003 field list.** Fields are added (`mode`, `contentRect`, `contentShare`); the decision is unchanged. Proposed: no ADR edit, and this plan is the record. The Product Owner may prefer a minor ADR-003 note.
- [x] **OQ-T7 Outline alpha.** Raising the result-preview hairline to alpha 0.5 also changes Fill result goldens. Confirm.

**PRD change requests named in FEAT-008 PRD section 11** (listed only, not applied; each target PRD gets a version bump and goes Under Discussion):

*FEAT-002 (Implemented, v1.3):*
1. Section 1: replace "It is crop-to-fill only: the whole W×H area is always covered by image content" with "Fill is the default; FEAT-008 adds Fit, which keeps the whole image and adds white borders".
2. Scope table row "Fill vs fit/pad modes: FEAT-008 (FEAT-002 is fill only)": FEAT-008 extends this crop screen and render.
3. Non-goals line "Fit/pad, letterbox, … (FEAT-008)": mark as delivered by FEAT-008, with no stretch still.
4. FR-7: in Fit, the decode reduction uses fw×fh in place of W×H.
5. FR-11: in Fit, `upscaleFactor = min(W/w, H/h)` (content scale) on the oriented source.
6. FR-19: also expose `mode`, `contentRect` and `contentShare`.
7. FR-24: also never log mode, content rect, content share or percents.

*FEAT-006 (Implemented):*
1. FR-9: Should becomes Must when the borders notice is present. The code already always shows it, so there is no code change.
2. FR-13: clarify that a neutral hairline drawn outside the image bounds is not an overlay, and that it is required when borders exist (FEAT-008 FR-23).
3. FR-18: the notice list gains "borders added", still FEAT-004's text path, so FEAT-006 adds no wording of its own.

*FEAT-004 (not named in section 11 but implied by the chosen wiring; minor):* the `Notice` list gains `bordersAdded`, set from the buffer and excluded from the outcome log (NFR-7).

## 13. UI design note
The Fit view, mode control, notices and combined confirmation change a real screen (FR-37). Before any design or build, the Product Owner is told. The screen is then designed with impeccable in lean mode: one short pass on Material 3 and the Booth theme, no image comps, no reviewer subagents, and one emulator screenshot per key state (Fill, Fit with side borders, Fit top/bottom with the small-share dialog, same shape, result with the borders notice). The final labels (PRD OQ-8) and the form-rule copy review (PRD OQ-12) happen in that pass. `FitMath`, the renderer, the controller, the notice path, the strings and the tests may go first.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve); OQ-T1 to OQ-T7 closed with their proposals |
