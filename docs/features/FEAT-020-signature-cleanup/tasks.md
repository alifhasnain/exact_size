---
id: FEAT-020-TASKS
title: Signature cleanup and auto-crop (FEAT-020, FEAT-021) — Implementation Tasks
status: Approved
version: 1.0
updated: 2026-12-06
links: [FEAT-020, FEAT-021, FEAT-020-TECH, ADR-010, ADR-003, ADR-004, ADR-005, FEAT-002, FEAT-004, FEAT-006, FEAT-008, FEAT-011, FEAT-016, FEAT-019, ROADMAP]
---

# FEAT-020 / FEAT-021 — Implementation Tasks

Milestone: R1 Phase B (MVP). FEAT-021 path first (PRD OQ-3, tech section 12), then FEAT-020. Work top to bottom, one task at a time. Each task is tagged **[021]**, **[020]** or **[020, 021]**.

Sizes: **XS** < 0.25 d, **S** ≈ 0.5 d, **M** ≈ 1 d. Sum ≈ 12.5 d plus Product Owner time; the tech estimate (≈ 3.4 pw) keeps the margin for extra tuning rounds (R1–R3) [Assumption]. Each task is one commit on its own: tick its box, add a `docs/CHANGELOG.md` line, commit. Files, contracts and rules are in tech sections 3, 4 and 8; tasks point there instead of repeating them.

**Decisions used:** PRD 1.1 OQ-1 (signature spec kind, else "This is a signature" off by default), OQ-5 (collected samples, NFR-8 exception); tech 1.0 OQ-6 (cleanup on the final W×H buffer), OQ-A (Centre unchanged), OQ-B (FR-17 on paper ≥ 252). Defaults kept: OQ-2 keep hue, OQ-7 cleanup on for signature, OQ-8 tuned in T09, OQ-10 decided at G3. No new ADR, package, permission or network.

**Test data:** CI uses generated pages only, built in code and labelled synthetic; no image file is committed. Tiers 2 and 3 live outside the repository and cloud sync, are processed only by local scripts that print numbers, and are never opened by an AI tool. No task commits images, data paths or file names with personal details.

**Device runs:** emulator Medium_Phone_API_36.1 (`-memory 2048`); run `adb devices` first, start it only if none is listed, never kill it. Only synthetic images go on the device.

## Decision gates
| Gate | Task | Passes when | Blocks |
|---|---|---|---|
| G1 Tier 2 go or drop | T08 | Generated pages are read by the bench within the timebox, or the Product Owner's drop rule is applied and recorded with the replacement done | T09 |
| G2 Blind review | T10 | The Product Owner's counts meet PRD section 3 on the real set (≥ 90% clear and same, ≥ 90% frame holds ink, 0 silent cut-offs) | T17 |
| G3 Design go | T12 | The Product Owner was told before any design work, said go, and the lean impeccable pass is recorded under Design notes | T13 |
| G4 Screenshots | T14 | The Product Owner accepts one emulator screenshot per key state | T15 to T17 |
| G5 Doc re-approval | T16 | The Product Owner types `/approve FEAT-002`, `/approve FEAT-008` (and `/approve ROADMAP` if it was Approved) | Feature cannot be marked Implemented |
| G-final | T17 | Analyze, full suite, privacy gates and CI green; run recorded below | Release |

## Tasks

### - [ ] FEAT-020-T01 — [021, shared] Engine: PaperField, ink map, synthetic page builder
- **Goal:** the shared paper/ink classification as pure integer Dart, tested in CI.
- **Implements:** FR-1, FR-10 (ink-robust field), FR-23, NFR-5, NFR-9 tier 1 · **ADRs:** ADR-010
- **Depends on:** — · **Size:** M
- **Files:** `lib/features/signature/domain/{paper_field,ink_map,cleanup_params}.dart`; `test/features/signature/support/synthetic_pages.dart`; `test/features/signature/domain/{paper_field,ink_map}_test.dart`
- **Scope:** Y and C; tile p90 field ≤ 32×32 (neighbour median for sparse tiles, 3×3 median + binomial), 16.16 bilinear lookup; strong/weak ink with hysteresis; detection thresholds in `CleanupParams`. Builder makes in-memory pages: strokes 1–8 px, curves, dots, black and blue ink, shadow gradient, tint, noise, blank page, table edge, specks, printed-text block, Indic-like multi-part shapes (R1).
- **Done when:** field on a shadow + tint page matches the generated paper within the test tolerance [Assumption: 6 levels], also with 30% ink cover; ink mask IoU ≥ 0.95 against truth on the stroke chart; blank page gives no ink; two runs give identical results; no `double` in pixel loops (review) and a test proves no `package:flutter` or `dart:ui` import under `domain/` (needed by T07); `flutter analyze` clean.

### - [ ] FEAT-020-T02 — [021] InkAnalysis: components, filters, clusters, ink box, notice stats
- **Goal:** the ink box the auto frame needs, with every PRD rule.
- **Implements:** FR-2, FR-3, FR-4, FR-7, FR-14 (dark-paper, faint-ink stats), FR-23 · **ADRs:** ADR-010
- **Depends on:** T01 · **Size:** M
- **Files:** `domain/ink_analysis.dart`, `test/features/signature/domain/ink_analysis_test.dart`
- **Scope:** 8-connected two-pass union-find in raster order; area, box, border contact, thickness; rules in the tech section 3 order; single-linkage clusters, most ink wins, raster ties; i-dot extension; box < 16 px → none; alpha < 128 excluded, `hasTransparency`; `darkPaper`, `faintInk`; payload-free exceptions, redacted `toString`.
- **Done when:** on synthetic pages: far specks ignored, i-dot and full stop kept (AC-2.1); dark table edge ignored, thin stroke touching the border kept (AC-2.2); blob > 15% ignored; signature + printed name + date → signature box (FR-4); Indic-like shape → one box; blank, all-black, 1×1 → no box, no throw (FR-7); dark and faint pages set the notices; equal results on rerun; analyze clean.

### - [ ] FEAT-020-T03 — [021] AutoFrameMath and CropController auto frame
- **Goal:** the auto frame as the initial `CropState`, never overwriting a user edit.
- **Implements:** FR-5, FR-6, FR-7, FR-8 · **ADRs:** ADR-010, ADR-004
- **Depends on:** T02 · **Size:** M
- **Files:** `domain/auto_frame_math.dart`; existing `CropSession` / `CropController` files; their tests and one widget test
- **Scope:** tech section 3 "Auto frame" and "Controller rules": D4 mapping, 10% margin, ratio widen, `CropMath.clamp`, `toCropRect`, `cutOff`; `autoFrame`, `edited`, `offerAutoFrame`, Reset, rotation, ratio, Fit/Fill save and restore, Auto frame off → FEAT-002 default; Centre unchanged (OQ-A).
- **Done when:** off-centre ink, target 300×80 → 3.75:1 integer rect per FEAT-002 FR-8, holds box + margin, inside the image, for all 8 orientations (AC-1.1); edge or oversize ink → clamped and `cutOff` (AC-3.2); offer applies only for the same `info`, Fill and unedited; each edit kind sets `edited`; Reset → auto frame (default if none); rotation unedited → new auto frame, edited → FEAT-002 rule; Fit→Fill restores auto frame and flag; widget test: a late result during a drag does not move the frame (R7); all existing FEAT-002 and FEAT-008 tests pass unchanged.

### - [ ] FEAT-020-T04 — [020, 021] SignatureAnalyzer isolate and SignatureController trigger state
- **Goal:** analysis off the UI thread, started only when the tools apply.
- **Implements:** FR-1, FR-15 (state), FR-18 (disable state), FR-20, FR-22, NFR-1, NFR-3, NFR-7, NFR-8 · **ADRs:** ADR-010, ADR-003, ADR-004
- **Depends on:** T03 · **Size:** M
- **Files:** `lib/features/signature/data/signature_analyzer.dart`, `lib/features/signature/presentation/signature_controller.dart`, `crop_outcome_log` codes; tests
- **Scope:** one decode at the preview sample (unpremultiplied), native buffer, bitmap recycled, power-of-two downsample ≤ 1,000, `InkAnalysis`; native cancel flag between stages and every 64 rows; frees in `finally`; runs after the preview decode, never with render (R5). Controller per tech section 2: spec kind signature → tools and cleanup on; else "This is a signature" off by default, turning it on starts the analyzer; state per image (AC-5.3); feeds `offerAutoFrame`; disposes `ui.Image` on new image and `end()`. Codes `AUTO_FRAME_USED`, `AUTO_FRAME_CUT_OFF`, `NO_INK_FOUND`, `ANALYSIS_FAILED`, `ANALYSIS_CANCELLED`.
- **Done when:** synthetic source → expected box through the isolate; cancel → `CANCELLED` with no live native allocation (tracked allocator); FEAT-002 damaged fixtures, blank, black, 1×1 → fallback code, no crash, default frame kept (NFR-7); signature spec runs the analyzer, manual target does not until the switch is on; tools off → no analyzer call; new image → defaults; no settings or preset write (fake store); log test: codes only, no numeric fields; analyze clean.

### - [ ] FEAT-020-T05 — [020] Cleanup, CleanupPlan, tone LUT, CleanupParams values
- **Goal:** the per-pixel cleanup function shared by preview and export.
- **Implements:** FR-10, FR-11, FR-12, FR-13, FR-14, FR-17, FR-19, FR-23 · **ADRs:** ADR-010
- **Depends on:** T02 · **Size:** M
- **Files:** `domain/cleanup.dart` (`Cleanup.apply`, `CleanupPlan`, `ContentMap`, LUT), `cleanup_params.dart`, `InkAnalysis.plan`; `cleanup_test.dart`
- **Scope:** tech section 3 "Cleanup mapping": divide by field (floor 64), 1,024-entry LUT with t_w and γ ≤ 2.2, hue-preserving scaling; no neighbourhood operation; plan once per image.
- **Done when:** on synthetic pages: paper median ≥ 245, p5–p95 ≤ 12, R, G, B within 5 (FR-10); stroke width change ≤ 0.5 px, IoU ≥ 0.95 (FR-13); darkest 1% ink ≤ 60, LUT monotone (FR-11); blue hue within 10°, black neutral (FR-12); blank ≥ 99.9% of pixels ≥ 235 (FR-14); paper ≥ 252: ≥ 99% within 3 levels, second pass ≤ 2 (FR-17); Fit `ContentMap` leaves border bytes unchanged (FR-19); same input → same bytes; analyze clean.

### - [ ] FEAT-020-T06 — [020] Render step 10, FR-16 golden, preview cleaning in the analyzer
- **Goal:** the exported file is what the switch shows; switch off changes nothing.
- **Implements:** FR-9, FR-15, FR-16, FR-18, FR-19, FR-20, FR-22, FR-23, NFR-2, NFR-3 · **ADRs:** ADR-010, ADR-003, ADR-005
- **Depends on:** T04, T05 · **Size:** M
- **Files:** `RenderRequest`, `CropRenderer`, `Reason` (+`CLEANUP_FAILED`), `SignatureAnalyzer`, `SignatureController`; tests
- **Scope:** step 10 after the FR-16 assert, in place, assert again, else free and `CLEANUP_FAILED`; alpha from `es_finish` → `CLEANUP_FAILED`, alpha never written; progress step `cleaned`; cancel every 64 rows. Analyzer cleans the preview buffer when opaque and requested → `ui.Image`; controller holds both images and `comparing`. Codes `CLEANUP_USED`, `CLEANUP_FAILED`.
- **Done when:** `cleanup == null` → bytes identical to every existing render golden (FR-16); with cleanup → exactly W×H, assert passes; injected failure → `CLEANUP_FAILED`, nothing handed to FEAT-004, buffer freed; alpha source → no alpha byte changed; Fit borders stay opaque white; preview vs export mean difference ≤ 3 levels [Assumption]; transparent → no cleaned preview; Compare swaps images with no new analyzer call; two renders give the same bytes; analyze clean.

### - [ ] FEAT-020-T07 — [020, 021] `tool/sigbench`: Dart CLI on the production engine
- **Goal:** tune and check on local data with production code, numbers only.
- **Implements:** NFR-9, NFR-8, FR-22 (numbers only) · **ADRs:** ADR-010
- **Depends on:** T06 · **Size:** M
- **Files:** `tool/sigbench/bench.dart`, `tool/sigbench/README.md` (rules, tiers, PPM conversion step, pinned tools), `tool/sigbench/test/`, `.gitignore`
- **Scope:** reads P6 PPM and optional truth (box, PGM mask) from `--set <dir>`; runs `InkAnalysis`, `AutoFrameMath`, `Cleanup.apply` at 300×80 and 140×60; tiers `quick` (60 fixed ids from a numbers-only list kept beside the data), `full` (315), `real` (50 photos + one-signature regions from a numbers-only region list, both outside the repo); prints PRD section 3 metrics per item index and in total; `--write-outputs <dir>` with canonical path resolution (`..`, symlinks, Windows case) refuses any location inside the repository; `--shuffle` writes left/right-shuffled pairs and the key into that folder. If `CropMath` needs `dart:ui`, run via `flutter test` instead of `dart run` [Assumption: not checked].
- **Done when:** on tier-1 pages written to a temp folder the bench prints the unit-test values; guard tests refuse the repo root, a subfolder, a `..` path and a symlink into the repo, and accept a temp dir; a test proves stdout holds no path or file name; `.gitignore` covers `*.ppm`, `*.pgm`, `tool/sigbench/out/`; `git status` shows no data file; analyze clean.

### - [ ] FEAT-020-T08 — [020, 021] OPTIONAL: Augraphy page generator (tier 2) — droppable
- **Goal:** exact stroke and frame truth on 315 real signature shapes.
- **Implements:** NFR-9 tier 2 · **ADRs:** —
- **Depends on:** T07 · **Size:** M, timebox 1 d. **Product Owner rule: drop it if it costs too much.**
- **Files:** `tool/sigbench/gen_pages.py`; README section (venv outside the repo, pinned Augraphy version for the FEAT-016 dev-tool note)
- **Scope:** places each scan on a larger page (some blue, some with a table edge), writes PPM page + box + mask outside the repo; metric run only with ShadowCast, LightingGradient, ReflectedLight, ColorPaper, NoiseTexturize, BrightnessTexturize, Gamma, LowLightNoise, SubtleNoise, Jpeg; robustness run (no stroke metric) adds the ink-altering and geometric ones. Runs with `python -I`, prints counts only.
- **Done when (G1):** the bench reads the generated quick 60 and prints every metric; **or** the drop is recorded below and the replacement is done: T01's builder gains cast-shadow edges, low-light noise, JPEG-like blocks and more Indic-like shapes, its tests pass, and T09 judges stroke and frame truth on it, paper and self-referenced IoU on tier 3, frame acceptance by T10. Lost: scale and Bengali/Devanagari shapes with known truth (R1).

### - [ ] FEAT-020-T09 — [020, 021] Tuning and measurement record
- **Goal:** freeze `CleanupParams` on evidence; record time and memory.
- **Implements:** FR-2 to FR-5, FR-10, FR-11, FR-13, FR-14, FR-17, NFR-1, NFR-2, NFR-3, NFR-9 (OQ-8) · **ADRs:** ADR-010
- **Depends on:** T08 (G1) · **Size:** M, timebox 1 d
- **Scope:** tune on quick 60 (or the T08 replacement), confirm on full 315 and real 50 + regions; freeze params, regenerate goldens. `integration_test/signature_timing_test.dart` on a generated 12 MP synthetic source prints analyzer ms, cleanup ms at 300×80 and at a 12 MP target, cancel latency and peak RSS delta on the R1 low-end device (or the emulator as proxy; say which). No time limit: responsiveness only. Cap the cleaned preview at 1,536 px if memory > +50 MB (R5).
- **Device (Product Owner, 2026-12-06):** the Product Owner's phone (Realme 2 Pro, about 3.8 GB RAM, Android API 36), not the emulator. It has more memory than the R1 2 GB assumption, so its memory figure is recorded as "4 GB phone", not as the 2 GB worst case.
- **Done when:** the record below holds numbers only (no file names) for every section 3 metric with pass/fail, 140×60 IoU (R3), time, cancel latency, memory; params and goldens in one commit. If a target still fails at the timebox, stop and report options (another round, PRD change, OQ-6 revisit, F3 field) to the Product Owner.

### - [ ] FEAT-020-T10 — [020, 021] Blind review gate (G2) on real photos
- **Goal:** the Product Owner judges legibility and auto frames; no AI sees them.
- **Implements:** FR-4, FR-5, FR-13, NFR-8, NFR-9 tier 3 · **ADRs:** —
- **Depends on:** T09 · **Size:** XS (agent) + Product Owner time
- **Scope:** the Product Owner runs `bench --tier real --write-outputs <dir outside the repo> --shuffle` and answers per item index: "clear and the same signature", "frame holds all ink plus margin", "ink cut with no notice". Outputs are never opened by an AI tool (this assistant included) and are deleted after the review.
- **Done when:** counts recorded below meet ≥ 90%, ≥ 90% and 0; output deletion noted with date. Fail: stop, back to T09 or a PRD change proposal.

### - [ ] FEAT-020-T11 — [020, 021] English strings in `app_en.arb`
- **Implements:** FR-21, NFR-4 (state texts), NFR-6 (English) · **ADRs:** —
- **Depends on:** T06 · **Size:** S
- **Scope:** keys with `@description` citing FEAT-020/021 FRs (tech section 7): "This is a signature", "Clean up signature", "Compare with original" and its toggle state, "Auto frame", "Auto frame applied", "Finding your signature…", the six section 8 messages, "Continue without cleanup", preview state descriptions, the OQ-10 line (shown only if G3 says so). No numbers, no concatenation. Other ARBs untouched.
- **Done when:** gen-l10n clean; English equals PRD section 8 exactly; FEAT-016 banned-claim scan passes; analyze clean.

### - [ ] FEAT-020-T12 — Design gate (G3): tell the Product Owner, one lean impeccable pass
- **Implements:** NFR-4 (design input), FR-6, FR-15 · **ADRs:** —
- **Depends on:** T11 · **Size:** XS
- **Scope:** stop and tell the Product Owner that UI on the crop step starts next (CLAUDE.md). After the go: one short impeccable pass on Material 3; no image comps, no reviewer subagents, no multi-round critique. Decide panel placement, switch order, Compare (hold + toggle), "Auto frame" label, notices (icon + text), progress, Continue-without dialog, Fit hiding, OQ-10 line, key states to screenshot. No code.
- **Done when:** the go and its date, the decisions and the state list are under Design notes; nothing under `lib/` changed.

### - [ ] FEAT-020-T13 — [020, 021] UI: panel, switches, Compare, Auto frame label, notices
- **Implements:** FR-5 (notice), FR-6, FR-7, FR-8, FR-9 (dialog), FR-14 (notices), FR-15, FR-18 (note), FR-20 (progress), NFR-2, NFR-4, NFR-6 · **ADRs:** ADR-010
- **Depends on:** T12 · **Size:** M
- **Files:** `lib/features/signature/presentation/signature_panel.dart`, `CropScreen`; widget tests
- **Scope:** per Design notes; polite announcements; preview semantics "cleanup on/off"; RTL mirrors controls only, never image or frame.
- **Done when:** widget tests: tools off → crop step and render request as today; each notice shows icon + text; Compare shows the original while held and via toggle; TalkBack name and state for both switches, Compare and Auto frame (AC-7.1); Arabic at 200% font without overflow, image and frame not mirrored (AC-7.2); targets ≥ 48 dp; Fit hides auto-frame controls; analyze clean.

### - [ ] FEAT-020-T14 — Screenshot acceptance gate (G4)
- **Implements:** NFR-4, FR-15 · **Depends on:** T13 · **Size:** XS
- **Scope:** on the emulator with generated synthetic pages only, one screenshot per key state from Design notes (at least: tools off; auto frame + cleanup on; Compare original; no ink; cut-off; transparent note; dark/faint notice; cleanup-failed dialog; Arabic 200%).
- **Done when:** the Product Owner accepts each state; acceptance and date recorded under Design notes.

### - [ ] FEAT-020-T15 — Translations: es, pt, hi, id, ar
- **Implements:** FR-21, NFR-6 · **Depends on:** T14 · **Size:** XS (agent) + Product Owner runs
- **Scope:** the Product Owner runs `/l10n-translate` for each language, one at a time; keys, ICU and placeholders identical to `app_en.arb`; status AI-reviewed only.
- **Done when:** five ARBs complete; gen-l10n and l10n parity tests pass; `docs/l10n/ai-review-log.md` has five entries; no "native" wording anywhere.

### - [ ] FEAT-020-T16 — Docs: FEAT-002 and FEAT-008 PRD changes, claims check, roadmap note
- **Implements:** FR-21 (claims), NFR-8; PRD OQ-3, OQ-4 · **Depends on:** T15 · **Size:** S
- **Scope:** FEAT-002 and FEAT-008 PRDs: minor bump, change-log lines from tech section 10, status Under Discussion until `/approve`; FEAT-016 claims register: no new claim, temp-copy claim covers the new intermediates, Augraphy dev-tool note if T08 ran; `docs/roadmap.md`: note that FEAT-021 is specified in FEAT-020 and built first (CLAUDE.md change rule if Approved); `docs/CHANGELOG.md`.
- **Done when:** diffs touch only those sections; G5 listed for the Product Owner.

### - [ ] FEAT-020-T17 — Final verification (G-final)
- **Implements:** FR-16, FR-22, NFR-5, NFR-8 (AC-8.2) · **Depends on:** T10 (G2), T14 (G4), T16 · **Size:** S
- **Scope:** `flutter analyze`; full suite; FEAT-016 gates: merged manifest has no new permission, `pubspec.yaml`/`pubspec.lock` no new package, no network class, log-field scan; `git ls-files` shows no image, data file or personal path added; push; CI run.
- **Done when:** everything green; Final verification record filled.

## Traceability
| Req | Tasks | Req | Tasks |
|---|---|---|---|
| FR-1 | T01, T04 | FR-17 | T05, T09 |
| FR-2 | T02, T09 | FR-18 | T02, T04, T06, T13 |
| FR-3 | T02, T09 | FR-19 | T05, T06 |
| FR-4 | T02, T09, T10 | FR-20 | T04, T06, T13 |
| FR-5 | T03, T09, T10, T13 | FR-21 | T11, T15, T16 |
| FR-6 | T03, T12, T13 | FR-22 | T04, T06, T07, T17 |
| FR-7 | T02, T03, T13 | FR-23 | T01, T02, T05, T06 |
| FR-8 | T03, T13 | NFR-1 | T04, T09 |
| FR-9 | T06, T13 | NFR-2 | T06, T09, T13 |
| FR-10 | T01, T05, T09 | NFR-3 | T04, T06, T09 |
| FR-11 | T05, T09 | NFR-4 | T11, T12, T13, T14 |
| FR-12 | T05 | NFR-5 | T01, T17 |
| FR-13 | T05, T09, T10 | NFR-6 | T11, T13, T15 |
| FR-14 | T02, T05, T09, T13 | NFR-7 | T04 |
| FR-15 | T04, T06, T12, T13, T14 | NFR-8 | T04, T07, T08, T10, T16, T17 |
| FR-16 | T06, T17 | NFR-9 | T01, T07, T08, T09, T10 |

## Tuning and measurement record (T08, T09; numbers only)
| Item | Value | Target | Pass |
|---|---|---|---|
| Tier 2 used or dropped (G1) | — | — | — |
| Section 3 metrics (paper, stroke, IoU, blank, FR-17, frame) | — | PRD section 3 | — |
| 140×60 IoU (R3) | — | ≥ 0.95 | — |
| Device (R1 low-end or emulator proxy); analyzer, cleanup ms; cancel latency | — | recorded, no limit | — |
| Peak memory delta | — | ≤ +50 MB | — |

## Blind review record (T10; counts only)
Clear and same: — / —. Frame holds ink: — / —. Silent cut-offs: —. Outputs deleted on: —.

## Design notes (T12, T14)
—

## Final verification record (T17)
—

## Open questions
- Is a physical R1 low-end device (about 2 GB) available for T09, or is the emulator proxy accepted?
- `CropMath` may import `dart:ui`; then the bench runs under `flutter test` (T07). Not checked: no code read for this plan.
- 17 tasks against the 12–16 aim: merging further would break the one-day rule.

## Instructions for Claude Code
- Read `prd.md`, `tech.md` and ADR-010 before starting a task.
- Implement only the current task; tick its box, add a `docs/CHANGELOG.md` line, commit it alone.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-06 | First draft |
| 1.0 | 2026-12-06 | Approved by the Product Owner (/approve FEAT-020-TASKS); T09 measures on the Product Owner's phone |
