---
id: FEAT-020-TECH
title: Signature cleanup and auto-crop (FEAT-020, FEAT-021) — Technical Plan
status: Approved
version: 1.0
updated: 2026-12-06
links: [FEAT-020, FEAT-021, FEAT-002, FEAT-004, FEAT-006, FEAT-008, FEAT-011, FEAT-015, FEAT-016, FEAT-019, ADR-001, ADR-003, ADR-004, ADR-005, ADR-010]
---

# FEAT-020 / FEAT-021 — Technical Plan

## 1. Summary
One shared, pure-Dart, integer (fixed-point) engine runs in worker isolates (ADR-010). **Analysis** (shared, FEAT-021 first): one reduced decode of the source gives a smooth *paper field* (a ≤ 32×32 grid of local paper colour) and an ink map; ink groups are filtered (specks, border blobs), clustered, and the largest cluster's box becomes the **auto frame**, handed to the existing `CropController` as its initial `CropState` only while the user has not edited. **Cleanup** (FEAT-020) is a per-pixel function of the pixel and the paper field: divide by the local paper colour (shadow and tint gone, paper white), then a monotone, capped tone curve applied by hue-preserving scaling. The same function and the same paper field produce the cleaned preview (once per image) and run in place on the final W×H buffer after FEAT-002's render (OQ-6 decided: final buffer). No new package, permission, network or C code.

## 2. Architecture impact
```mermaid
flowchart LR
  P[SourceProbe] --> PV[PreviewDecoder isolate] --> UI[CropScreen]
  P --> SA[SignatureAnalyzer isolate: decode ≤2048, analysis, cleaned preview] --> SC[SignatureController]
  SC -->|autoFrame, only if unedited| CC[CropController]
  UI -->|RenderRequest + CleanupPlan?| R[CropRenderer isolate: steps 1-9, then 10 cleanup + re-assert] --> F4[FEAT-004]
```
- **New:** `lib/features/signature/` (domain engine, data analyzer, presentation controller and panel). **Changed:** `CropSession`/`CropController` (auto frame, edited flag, Reset), `RenderRequest`/`CropRenderer` (optional step 10), `crop_outcome_log` (codes), `CropScreen` (panel, label, notices; UI after the design pass), ARB files.
- Nothing changes when the tools are off: no analyzer run, `RenderRequest.cleanup == null`, today's render bytes (AC-5.2).
- Trigger (OQ-1, decided): tools apply when `appliedSpec(appliedPresetProvider, targetForm, forms)?.$2.kind == SpecKind.signature` (the preset still matches the five values), else only after the user turns on "This is a signature" (off by default). Turning it on starts the analyzer. State is per image, in memory (AC-5.3).

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `PaperField` | domain | ≤ 32×32 grid of RGB paper colour in raw source coordinates; fixed-point bilinear lookup. Sendable (a few KB) | New |
| `InkAnalysis` (engine) | domain | From an RGB(A) image ≤ 1,000 px long side: luminance/chroma, paper field, ink map with hysteresis, 8-connected labels (two-pass union-find, raster order), filters, clusters, ink box, notice stats, tone parameters. Pure function, integer maths | New |
| `AutoFrameMath` | domain | Ink box (raw) → D4 to oriented space → margin, ratio widen, `CropMath.clamp` → `CropState` + `cutOff` flag | New |
| `Cleanup` | domain | `apply(bytes, w, h, stride, CleanupPlan, ContentMap)` in place: per pixel, field lookup, division, LUT, hue-preserving scaling. `ContentMap` maps output pixels to raw source coordinates (crop rect or Fit content rect, D4) | New |
| `CleanupParams` | domain | All thresholds in one const class ([Assumption] values, tuned per OQ-8); part of the app version (FR-23) | New |
| `SignatureAnalyzer` | data | Worker isolate: one decode at the preview sample (`decodeSampled`, unpremultiplied), copy to native buffer, recycle bitmap, box-downsample by a power of two to ≤ 1,000 for analysis, then (if opaque) clean the preview-size buffer in place and return it as `TransferableTypedData` → `ui.Image`. Cancel flag in native memory, checked between stages and every 64 rows | New |
| `SignatureController` | state | Per-image switch states (`isSignature`, `cleanupOn`, default per OQ-1/OQ-7), analysis result, cleaned preview image, `comparing` flag, notices; disposes the `ui.Image` on new image or `end()` | New |
| `CropSession` / `CropController` | state | `+autoFrame (CropState?)`, `+edited (bool)`, `offerAutoFrame()`; Reset → auto frame when present; rotation and Fit→Fill use the auto frame while unedited | Changed |
| `RenderRequest` / `CropRenderer` | data | `+CleanupPlan? cleanup`; step 10 after the FR-16 assert: `Cleanup.apply` in place on the opaque RGB buffer, assert again, else free and return `CLEANUP_FAILED` | Changed |
| `SignaturePanel`, auto-frame label, notices | UI | Switches, Compare (hold + toggle), "Auto frame" text label, notices; designed in the impeccable pass first (section 7) | New |
| `tool/sigbench/` | dev tool | Dart CLI running the same engine on PPM files (tiers 1–3), prints numbers only; optional Python page generator for tier 2 | New, not shipped |

**Ink detection (FR-1 to FR-4, FR-7).** On the analysis image A (raw orientation, alpha < 128 excluded): Y = (77R+150G+29B)>>8, C = max−min. Paper field: tiles of ⌈long/32⌉ px; per tile the 90th-percentile Y and the mean RGB of pixels at or above it (robust while ink covers up to ~80% of a tile, so 30% ink in a frame does not darken it, FR-10); tiles with fewer than 8 valid pixels take the neighbour median; then a 3×3 median and a 3×3 binomial pass on the grid. Ink: strong if `Pᵧ−Y ≥ max(24, 0.20·Pᵧ)` or (`C−C_paper ≥ 40` and `Y ≤ Pᵧ−8`); weak at half those thresholds; weak pixels kept only when 8-connected to strong ones (hysteresis keeps faint stroke ends, drops texture). Components: area, box, border contact, thickness ≈ 2·area/perimeter. Rules in order: (FR-3) drop if touching the border and thickness > max(4 px, 1% of short side), or area > 15% of A; (FR-4) cluster the rest by single linkage, box gap ≤ 0.5 × median height of components ≥ 0.02% of A; winner = most ink pixels, ties by raster order; (FR-2) components < 0.02% of A are dropped unless within one ink-box height of the winning cluster's box, where they extend it. (FR-7) box long side < 16 px → `NO_INK_FOUND`.

**Auto frame (FR-5, FR-6).** Box mapped through `CropMath.orientation(info, turns)`; add 10% of its longer side per side; widen one axis to W:H about the box centre → `CropState(cx, cy, cw)`; `CropMath.clamp` shifts it inside, limits to [minWidth, cover]; `toCropRect` gives the FR-8 integer rect. `cutOff` = the rounded rect does not contain the box → "may be cut off" notice. Analysis stays in raw coordinates, so rotation and a new target ratio only re-run this pure step.

**Controller rules (FR-6, FR-8, AC-1.3).** Edits = drag, pinch, handle, move, zoom, centre; they set `edited = true`. `offerAutoFrame` applies only if the session is the same image (`identical(info)`), Fill mode and `!edited`; a late result never moves an edited frame. Rotation while unedited → auto frame for the new turns; edited → FEAT-002 rule. New target ratio: FEAT-002 already restarts the crop, so the auto frame for the new ratio is used. Reset → auto frame and `edited = false` (default frame if none). Fit hides the auto-frame controls; `savedFill` keeps the auto frame and its `edited` state; Fit→Fill with changed turns starts from the auto frame. Centre keeps FEAT-002's meaning (OQ-A decided); the default frame is reached by turning "Auto frame" off.

**Cleanup mapping (FR-9 to FR-14, FR-17, FR-19).** Per output pixel: P = field at its raw source coordinate (16.16 fixed point). (1) Normalise: n_c = min(255, c·255/max(P_c, 64)) — paper → 255, tint and shadow divided out, black stays neutral; the floor 64 is the first gain cap. (2) t = Y(n)/255 → L' via a 1,024-entry LUT: `L' = 255` for t ≥ t_w, `255·(t/t_w)^γ` below (continuous, monotone, no threshold, FR-11). t_w = clamp(1 − 3σ_paper, 0.85, 0.99) from paper noise measured in the analysis; γ = clamp(ln(60/255)/ln(t₁/t_w), 1, 2.2), t₁ = darkest 1% of kept ink, so already dark ink is not darkened again (FR-11, FR-17) and γ ≤ 2.2 caps the slope (FR-14). (3) Hue-preserving scaling: darkening scales toward black (`n·L'/Y`), lightening toward white (`255 − (255−n)·(255−L')/(255−Y)`); both keep HSV hue and never clip (FR-12). No neighbourhood operation touches output pixels (FR-13). LUT and parameters are computed once per image from the analysis (frame-independent), so preview and export use identical maths. In Fit, `ContentMap` covers the content rect only; white borders are skipped (FR-19).

**Preview vs export (FR-15).** Same `CleanupPlan` (field + LUT), same `Cleanup.apply`; the only difference is the input resample (preview: power-of-two decode; export: region decode + Catmull-Rom). Compare swaps two prepared `ui.Image`s, no recompute (NFR-2). FEAT-006 then shows the real encoded file.

## 4. API contracts
In-process Dart only; no endpoints.
```
Future<AnalysisResult> SignatureAnalyzer.analyze(SourceHandle src, SourceInfo info,
    {required bool cleanedPreview, CancelSignal? cancel})
  Ok  { InkAnalysis a; ui.Image? cleaned }   // cleaned == null if transparent or not requested
  Err { CANCELLED | ANALYSIS_FAILED | probe/decode Reasons }
InkAnalysis { PaperField paper; IntRect? inkBox /*raw*/; bool hasTransparency;
              CleanupPlan plan; Set<SignatureNotice> notices /*darkPaper, faintInk*/ }
(CropState, bool cutOff)? AutoFrameMath.frame(InkAnalysis a, SourceInfo info, Target t, int turns)
void Cleanup.apply(Uint8List rgb, int w, int h, CleanupPlan p, ContentMap m)   // in place, total
RenderRequest { …; CleanupPlan? cleanup }     // null = today's path, byte-identical
Reason += CLEANUP_FAILED                      // nothing handed off; UI offers "continue without"
```
`PixelBuffer` (ADR-003) is unchanged: same buffer, same ownership, cleaned in place before handover.

## 5. Data model
Memory only, per image: `InkAnalysis` (KB), switch states, cleaned preview `ui.Image`. Nothing persisted: no settings, presets, cache, thumbnails or files (FR-22). No temp files: analysis and cleanup work on native/heap buffers freed in `finally`, so FR-20's temp cleanup reduces to freeing on finish, cancel, back, new image and `end()`.

## 6. Integrations
None new. Existing jnigraphics/JNIgen decode path (ADR-004) and `dart:ffi` memory. No package added to `pubspec.yaml`; FEAT-016 gates unchanged (no permission, network class or SDK). Dev only: the optional tier-2 generator needs Python with Augraphy in a venv outside the repository; it is never a pub or app dependency, but its pinned version is listed in `tool/sigbench/README.md` for the FEAT-016 dev-tool note.

## 7. Security, privacy, UI
- **Logs (FR-22):** new enum codes only: `AUTO_FRAME_USED`, `AUTO_FRAME_CUT_OFF`, `NO_INK_FOUND`, `ANALYSIS_FAILED`, `ANALYSIS_CANCELLED`, `CLEANUP_USED`, `CLEANUP_FAILED`. Engine exceptions are payload-free types; `on Object` maps to a code; `toString()` of state classes is redacted (as `CropSession`).
- **Data:** signature pixels never leave memory; the cleaned preview is not cached; the crop step keeps FEAT-002 FR-26 recents hiding. No PCI-DSS scope, no money.
- **Strings (FR-21):** new ARB keys with descriptions, no concatenation, no numbers: "This is a signature", "Clean up signature", "Compare with original" (hold) and its toggle state, "Auto frame", "Finding your signature…", the six section 8 messages, "Continue without cleanup", preview state descriptions ("Preview, cleanup on/off"), optional OQ-10 line. Translated through `/l10n-translate` (AI-reviewed only). Banned-claim list applies.
- **UI:** real screen work on the crop step. Before any UI is built, the Product Owner is told and one lean impeccable pass (Material 3, no comps, one screenshot per key state) designs the panel, label, notices and Compare. Not designed here. Engine, controller and strings may proceed first.

## 8. Requirement coverage
| Req | How it is met |
|---|---|
| FR-1 | `SignatureAnalyzer` decodes at the preview sample, downsamples to ≤ 1,000; paper field + ink map; no model/network/permission; same field feeds cleanup |
| FR-2 | Speck rule after clustering; i-dots within one box height extend the box |
| FR-3 | Border + thickness rule, 15% area rule; thin border ink kept |
| FR-4 | Single-linkage clusters, most ink wins, raster-order ties |
| FR-5 | `AutoFrameMath` margin, ratio widen, `CropMath.clamp`, `toCropRect`; `cutOff` notice |
| FR-6 | `edited` flag, `offerAutoFrame` guard, Reset → auto frame, rotation/ratio recompute only while unedited, "Auto frame" label; FEAT-002 actions untouched (Centre: OQ-A) |
| FR-7 | Box < 16 px → default frame + non-blocking message; Continue unaffected |
| FR-8 | Panel hides auto-frame controls in Fit; `savedFill` keeps auto frame |
| FR-9 | Step 10 after render on W×H RGB in place; FR-16 assert re-run; failure frees, `CLEANUP_FAILED` |
| FR-10 | Tile p90 paper field, median + binomial smoothing, division to 255; ink-robust percentile |
| FR-11 | Continuous LUT curve, γ from darkest-1% ink to ≤ 60 |
| FR-12 | Scaling toward black/white keeps hue; division neutralises paper tint so black stays neutral |
| FR-13 | Per-pixel function of pixel + smooth field only; checked by stroke chart and IoU (section 9 tests) |
| FR-14 | Floor 64 on paper divisor, γ ≤ 2.2, adaptive white point; dark-paper and faint-ink notices from analysis stats |
| FR-15 | Switch + Compare (hold, toggle); same `CleanupPlan` and function for preview and export; state per image in memory |
| FR-16 | `cleanup == null` skips step 10 entirely; golden test: identical bytes |
| FR-17 | Adaptive t_w and γ make a second pass near-identity; conflict with FR-10 on 246–250 paper: OQ-B |
| FR-18 | Analyzer scans alpha; switch disabled with note; renderer skips if `es_finish` reports alpha (→ `CLEANUP_FAILED` dialog), alpha never written |
| FR-19 | `ContentMap` = Fit content rect; borders untouched |
| FR-20 | Worker isolates, native cancel flag, progress after 500 ms (analyzer indicator, render step `cleaned`), no temp files |
| FR-21 | ARB keys, FEAT-019 flow, plain short notices |
| FR-22 | Enum codes only; redacted `toString`; nothing persisted |
| FR-23 | Integer/fixed-point engine, raster-order labelling, params constant per app version; same device gives same bytes (also across devices for the engine part) |
| NFR-1 | Default frame first; auto frame arrives later; time measured with `sigbench --device` timing log (numbers only) |
| NFR-2 | Cleanup off the UI thread; Compare swaps prepared images |
| NFR-3 | Analyzer peak ≈ preview buffer 12.6 MB + analysis 4 MB + labels 4 MB + transfer copy 12.6 MB + cleaned `ui.Image` 12.6 MB ≈ 46 MB at 2048×1536 [Fact: arithmetic]; render +0 (in place). Above budget → cap cleaned preview at 1,536 px (R5) |
| NFR-4 | 48 dp controls, polite announcements ("Auto frame applied", cleanup state), icon + text notices; verified after the design pass |
| NFR-5 | Nothing downloaded |
| NFR-6 | Six languages, RTL mirroring of controls only; image and frame physical |
| NFR-7 | Tiny/blank/black/corrupt → `NO_INK_FOUND` or `ANALYSIS_FAILED` → FEAT-002 behaviour; 200 MP decoded at preview sample; fuzz with T02 damaged fixtures |
| NFR-8 | Section 7; test-data rules below |
| NFR-9 | Three-tier test plan below |

**Test plan.** (1) *CI, in repo, labelled synthetic:* generated stroke charts (lines 1–8 px, curves, dots, black and blue), composited on synthetic shadow gradients, tints, noise and JPEG; blank pages; table edge, specks, printed-text blocks; exact truth → stroke width ≤ 0.5 px, IoU ≥ 0.95, paper ≥ 245 / spread ≤ 12, blank ≥ 99.9% ≥ 235, frame holds box, FR-16 identity, determinism (two runs, same bytes), preview-vs-export mean difference ≤ 3 levels [Assumption]. Unit tests for every rule; widget tests for controller guards. (2) *Optional, local:* `tool/sigbench/gen_pages.py` (Augraphy, geometry-safe augmentations only for metrics; ink-altering/geometric ones in a robustness run without stroke metrics) places the 315 scans on pages (optionally blue, table edge) and writes PPM pages + truth (box, mask) to a folder outside the repo; `dart run tool/sigbench/bench.dart --set <dir>` runs the production engine and prints section 3 metrics. Quick set 60 for tuning, all 315 for the final check. (3) *Local real photos:* the 50 photos and one-signature regions, converted to PPM locally; bench prints paper metrics and before/after ink-map IoU (no truth needed); `--write-outputs <dir>` (refused inside the repo) writes cleaned images only for the Product Owner's blind review and auto-frame yes/no check. Rules: data and paths never committed (`.gitignore`, path check), output numbers only, never opened in AI tools. **If tier 2 is dropped:** stroke width and exact IoU/frame truth come from the CI synthetic pages (extended with more degradations); IoU and paper metrics from tier 3 (self-referenced); frame acceptance from the Product Owner's yes/no on tier 3. Lost: scale and Bengali/Devanagari shapes with known truth (R1).

## 9. Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| R1 Bengali/Devanagari signatures split into several components; cluster rule cuts part of a signature without a notice | Medium | High | Gap relative to component height; 260 Indic scans in tier 2; if tier 2 dropped, add Indic-like synthetic shapes and watch tier 3 |
| R2 Hard cast shadow edge leaves a visible band or counts as ink | Medium | Medium | Small tiles, median smoothing; border rule; 9 strong-shadow tier-3 photos; accept residue, never invent strokes |
| R3 Small targets (140×60): export thinner/lighter than preview after Catmull-Rom | Medium | Medium | FEAT-006 shows the real file; tier-1/2 check at 140×60; trigger to revisit OQ-6 if IoU < 0.95 there |
| R4 FR-17 cannot hold together with FR-10 on paper 246–250 | High | Low | OQ-B; measure FR-17 on scans with paper ≥ 252 |
| R5 Analyzer memory ~46 MB on 2 GB devices with ads loaded | Medium | High | Run after the preview decode, never in parallel with render; cap cleaned preview at 1,536 px; measure RSS on the R1 device |
| R6 Dart per-pixel speed: slow on 24 MP photo targets, slow cancel | Low | Low | No time limit; cancel every 64 rows; move only `Cleanup.apply` to C if needed (ADR-010 consequence) |
| R7 Late analysis overwrites a frame the user is moving | Low | High | `edited` guard + `identical(info)`; widget test for the race |
| R8 Test data leaks via outputs, paths or commits | Low | High | Output dir refused inside repo; numbers-only stdout; `.gitignore`; Augraphy venv and data outside repo |
| R9 Augraphy setup costs too much | Medium | Low | Tier 2 optional; replacement above |
| R10 A form rejects an edited signature | Low | Medium | OQ-10 line; cleanup is visible and switchable |

## 10. Decisions
- **ADR-010** (Proposed): pure Dart fixed-point engine in worker isolates; paper-field division + capped monotone tone curve; component rules for ink. Main alternative: C in `es_codec`.
- Relies on ADR-003 (buffer unchanged, cleaned in place), ADR-004 (decode path, D4), ADR-005 (resample before cleanup).
- **OQ-6 decided here:** cleanup on the final W×H buffer. Keeps FEAT-002's contract and assert, one resample, Fit borders trivial, no extra memory. Revisit trigger: R3.
- **PRD changes needed (OQ-4)**, draft change-log lines:
  - FEAT-002: `| 1.x | 2026-12-xx | The initial crop may come from FEAT-021's auto frame; Reset returns to it when present; render gains optional step 10 (FEAT-020 cleanup, assert re-run, CLEANUP_FAILED); new log codes (FR-24). Under Discussion until re-approved |`
  - FEAT-008: `| 1.x | 2026-12-xx | Fit hides FEAT-021 auto-frame controls; FR-4 restore keeps the auto frame and its unedited state; Fit→Fill after rotation starts from the auto frame; FEAT-020 cleanup touches the content rect only, FR-9 borders unchanged. Under Discussion until re-approved |`
  - FEAT-020: AC-1.3 wording per OQ-A; FR-17 measurement per OQ-B.

## 11. Deliberately left out
"Make ink black" (OQ-2, Could); ruled-line, stamp, text removal (OQ-9); per-frame cleanup statistics (curve is per image); deskew or perspective; C/NEON or GPU paths; persisting any switch; iOS.

## 12. Open questions
- **OQ-A** Decided 2026-12-06 (Product Owner): the recommended option. AC-1.3 says "Centre frame" returns FEAT-002's default, but FEAT-002's Centre keeps zoom and Reset gives the default. Recommended: Centre unchanged, Reset → auto frame, default frame reached by turning "Auto frame" off. Alternative: Centre → default frame when an auto frame exists.
- **OQ-B** Decided 2026-12-06 (Product Owner): the recommended option, FR-17 is measured on scans with paper ≥ 252. FR-17 (≤ 3 levels on a clean scan) conflicts with FR-10 (paper → white) when paper is 246–250 (tier-2 scans). Recommended: measure FR-17 on scans with paper ≥ 252, or count paper moving to 255 as allowed.
- **OQ-2** keep hue (implemented). **OQ-3** build analysis + FEAT-021 first; effort ≈ 3.4 pw (analysis + frame 0.8, cleanup 1.0, sigbench + tuning 0.8, UI 0.6, strings 0.2) vs 2.0 on the roadmap [Assumption]. **OQ-4** see section 10. **OQ-7** cleanup default on for signature presets and after "This is a signature" (assumed). **OQ-8** all thresholds in `CleanupParams`, tuned on the quick 60, confirmed on 315 + 50. **OQ-9** out. **OQ-10** proposed line when cleanup is on: "Some forms need an unedited signature. Check the form's rules."

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-06 | First draft |
| 0.2 | 2026-12-06 | OQ-A and OQ-B decided (recommended options); PRD FEAT-020 1.1 records the AC-1.3 and FR-17 wording |
| 1.0 | 2026-12-06 | Approved by the Product Owner (/approve FEAT-020-TECH); non-blocking OQ-2, OQ-3, OQ-4, OQ-7 to OQ-10 keep their recommended handling |
