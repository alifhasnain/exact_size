---
id: FEAT-008-TASKS
title: Fill vs fit modes — Implementation Tasks
status: Approved
version: 1.0
updated: 2026-12-01
links: [FEAT-008, FEAT-008-TECH, FEAT-002, FEAT-004, FEAT-006, FEAT-011, FEAT-016, FEAT-018, FEAT-019, ROADMAP, ADR-001, ADR-003, ADR-004, ADR-005]
---

# FEAT-008 — Implementation Tasks

Milestone: first update after launch, per PRD OQ-3 and tech OQ-T4 (both closed at their defaults). The roadmap still shows R1 Phase B until gate G-R passes. Work top to bottom, one task at a time.

Sizes: **XS** < 0.1 d, **S** ≈ 0.25 d or less, **M** ≈ 0.5 d. Each task is one PR. Files, contracts and test names are in tech sections 2 to 8. Tasks point to those sections instead of repeating them.

**Decisions used:** PRD 1.0: OQ-1 to OQ-12 at their defaults (white only, Fill default, per-image memory, option A three rows, confirmation under 25%, no Fit controls, no counter). Tech 1.0: OQ-T1 (Reset hidden in Fit), OQ-T2 (a Fit failure fails CI, with one `engineReview` per spec), OQ-T3 (the measured NFR-3 distance replaces 8 px if larger), OQ-T4 (out of R1), OQ-T5 (AC-3.2 = `CropMath.initial`), OQ-T6 (no ADR-003 edit), OQ-T7 (result outline alpha 0.5, Fill result goldens re-recorded). No new ADR. No new package, Gradle dependency, permission or network call.

**Test devices and pushes:**
- Local device runs use the emulator **Medium_Phone_API_36.1** (`-memory 2048`). Run `adb devices` first. Start the emulator only if none is listed, and never kill it (CLAUDE.md, Budget).
- **API 28 runs only in CI**, through the existing `crop_data_matrix` and preset steps. `ci.yml` does not change.
- **Four pushes only: P1 (G1, after T03), P2 (G2, after T09), P3 (G4, after T18), P4 (G-final, after T20).** Before each push, run `flutter analyze` and `flutter test` locally, and both must be green. Commits between pushes stay local.
- **API 28 flake rule** (from FEAT-018): a failed CI integration job may be re-run once. If it fails again, stop and report to the Product Owner.
- **Safety:** test images are synthetic only (generated gradients, noise and marked-edge sources, plus the existing `crop_fixtures`). Any form name is `[FORM_NAME]`, and any sensitive value is `[PLACEHOLDER]`. Never log, print or commit the mode, content rect, content share, percent or border geometry. Tools print row IDs, PASS/FAIL and hashes only. No real photo, signature or card goes anywhere.

## Decision gates
| Gate | Task | Passes when | If it fails / what it blocks |
|---|---|---|---|
| G0 PRD re-approvals | T01 → Product Owner | The Product Owner types `/approve FEAT-008` (1.1, AC-3.2 clarification), `/approve FEAT-002`, `/approve FEAT-004` and `/approve FEAT-006`. After T20, the Product Owner types `/approve FEAT-00x implemented` to restore `Implemented` on FEAT-002, 004 and 006 | **`/approve FEAT-008` blocks every code task (T02 onward)**, because CLAUDE.md allows no product code while the PRD is not Approved. `/approve FEAT-002` blocks T04 and later. `/approve FEAT-004` blocks T13. `/approve FEAT-006` blocks T13 and T14 |
| G-R Roadmap placement | T01 → Product Owner | The Product Owner approves the roadmap edit proposed in T01, or keeps FEAT-008 in R1 (about 26.5 pw). The orchestrator applies the edit only after approval. This task list does not edit the roadmap | Must be decided **before T02**. With no feature flag, any Fit code merged to `main` before the R1 release build ships in R1 (Open item 1) |
| G1 Fill baseline | T03 | Host and API 36.1 Fill SHA-256 baselines are committed. Local `flutter analyze` and `flutter test` are green. Then push **P1**: the CI build is green and the API 28 job prints the Fill SHA lines | **Blocks T04.** The stride change must not start before the baseline exists (tech R3) |
| G-N3 NFR-3 number | T06 | The measured distance is 8 px or less: nothing to do. If it is above 8 px, the orchestrator proposes a FEAT-008 PRD minor bump with the measured number (OQ-T3), and the Product Owner re-approves it | Blocks the NFR-3 assertion in T08 only |
| G2 Data layer | T09 | On API 36.1, `crop_data_matrix` passes with the Fill SHA gate, the Fit rows and the dual-mode preset run. Local `flutter analyze` and `flutter test` are green. Then push **P2**: CI API 28 is green, the Fill SHAs equal the API 28 baseline, and Fit preset failures fail the job (OQ-T2) | Blocks T10 |
| G3 Design | T10 | The Product Owner accepts `design.md`, including the final labels (OQ-8) and the form-rule copy (OQ-12) | **Blocks T11 and every UI task (T14 to T18)** |
| G4 UI and strings | T18 | The UI, notice, strings and six-locale tests are green locally with `flutter analyze` and `flutter test`. Then push **P3**: CI green | Blocks T19 |
| G-final | T20 | The Product Owner accepts the key-state screenshots, the memory and offline rows pass, and local `flutter analyze` and `flutter test` are green. Then push **P4**: CI green | T20 stays unticked. G0's `implemented` re-approvals wait for it |

## Tasks

### - [x] FEAT-008-T01 — PRD change requests and AC-3.2 clarification (docs only); roadmap proposal
- **Implements:** FR-2, FR-10, FR-11, FR-22, FR-23, FR-24, FR-34 (enablers), tech section 12, OQ-T5 · **ADRs:** —
- **Depends on:** —
- **Size:** XS (≈ 0.05 d)
- **Scope:** apply the change requests listed in tech section 12. Each file gets a minor version bump, `updated: 2026-12-01`, status `Under Discussion`, and one Change log line that cites FEAT-008-TECH section 12.
  - `docs/features/FEAT-002-crop-resize/prd.md` (1.3 → 1.4): items 1 to 7 (section 1 wording, scope row, non-goals line, FR-7, FR-11, FR-19, FR-24).
  - `docs/features/FEAT-006-*/prd.md`: items 1 to 3 (FR-9 Must when the borders notice is present; FR-13 hairline outside the bounds is not an overlay; FR-18 notice list gains "borders added" through the FEAT-004 text path).
  - `docs/features/FEAT-004-*/prd.md`: `Notice` list gains `bordersAdded`, set from the buffer and excluded from the outcome log (NFR-7 there).
  - `docs/features/FEAT-008-fill-fit-modes/prd.md` (1.0 → 1.1): AC-3.2 replaces "[Assumption: matches FEAT-002 rotate behaviour, Stage 6 confirms]" with "Fill starts from `CropMath.initial` for the new rotation, which equals FEAT-002's rotate reducer at full cover (tech OQ-T5)". Update section 9 row "Manual rotate in Fit" to match, if it needs it.
  - **Roadmap (proposal only, not edited):** tell the Product Owner the proposed `docs/roadmap.md` change for G-R. The FEAT-008 row's effort goes from 0.4 to 1.1 pw and its RICE from 8000 to about 2909 (4000 × 1 × 80% ÷ 1.1). Its release moves from R1 Phase B to the first update after launch (OQ-3, OQ-T4), and the R1 total drops by 0.4 pw.
  - Committed locally and pushed with P1.
- **Done when:** `git diff` shows only those four PRD files, each with a version bump, a Change log line and status `Under Discussion`. No code, roadmap or ADR changed. The Product Owner is told that G0 (four `/approve` commands) and G-R are needed, and which tasks each one blocks.

### - [x] FEAT-008-T02 — `FitMode` enum and pure `FitMath.layout` with table tests
- **Implements:** FR-1 (two values), FR-6, FR-7, FR-12 (pure), FR-13 (geometry), FR-21 (`small`), FR-34 (redacted `toString`), NFR-8, NFR-9 (ratio sweep) · **ADRs:** —
- **Depends on:** G0 (`/approve FEAT-008`), G-R
- **Size:** M (0.5 d)
- **Scope:** `FitMode { fill, fit }` in the compression `pixel_buffer.dart` (enum only; no interface change yet). New `fit_math.dart` in the crop domain (`FitLayout`, `BorderAxis`, `FitMath.layout`, `FitMath.smallShare = 0.25`; tech section 4). New `test/.../crop/domain/fit_math_test.dart`.
- **Done when:** `flutter test` on `fit_math_test.dart` passes with:
  - the AC-1.1, 1.2, 6.1, 6.2, 6.3, 7.1 and 7.2 examples giving the PRD sizes, offsets and percents (for example, 4000×300 into 300×300 gives 300×23 at y = 138, 8%);
  - odd leftovers on both axes going right or bottom;
  - 1×1 into 300×80, equal ratio and 1001×1000 giving `hasBorders` false;
  - a sweep from 1:10000 to 10000:1 with sides between 1 and W or H, `percent` between 1 and 99 when there are borders, and no overflow;
  - `small` true exactly when `4·w·h < W·H`;
  - `toString()` containing no digits of the geometry.

  `FitMode` has exactly two values. `flutter analyze` is clean.

### - [x] FEAT-008-T03 — Fill SHA-256 regression baseline (before any `es_resample` change) — gate G1, push P1
- **Implements:** FR-2 (regression gate), NFR-8, NFR-10 · **ADRs:** ADR-005, ADR-004
- **Depends on:** T02
- **Size:** S (0.2 d)
- **Scope:**
  - New `test/.../crop/data/fill_sha_baseline.dart`, a const map keyed `host:<case>` and `api<N>:<row>` to SHA-256 hex.
  - New host test `fill_regression_test.dart`: Fill renders of the existing golden and orientation fixtures, compared with the baseline.
  - `integration_test/crop_data_matrix.dart`: each Fill row hashes its pixel buffer. An API listed as recorded must match the baseline, and a missing row fails. On an API not yet recorded, the test prints `FILL-SHA <rowId> <sha>` and passes.
  - Record the host and API 36.1 values with today's unchanged code. Then run G1 and push **P1**.
- **Done when:**
  - The host test passes against the committed host values.
  - `crop_data_matrix` on API 36.1 passes against the committed api36 values.
  - A planted one-byte change in one baseline makes each test fail.
  - `git diff` shows no change under `lib/` or `native/`.
  - P1 CI is green, and the API 28 log holds the `FILL-SHA` lines (row IDs and hashes only).
  - The result is recorded in the Test record.

### - [x] FEAT-008-T04 — `es_resample` `out_stride`, Dart `outStride`, regenerated bindings
- **Implements:** FR-2, FR-9, FR-10 (one resample into a sub-rect), NFR-3 (buffer bytes) · **ADRs:** ADR-005, ADR-003
- **Depends on:** T03 (G1, P1), G0 (`/approve FEAT-002`)
- **Size:** S (0.25 d)
- **Scope:**
  - First commit: add the API 28 values from the P1 CI log to `fill_sha_baseline.dart` and mark API 28 as recorded.
  - Then add `out_stride` to `es_resample` in `es_codec` (it must be at least `out_w*4`, otherwise an error code). Add `{int? outStride}` to the Dart `resample`, where null means `out_w*4`, and regenerate the bindings. Fill callers stay unchanged.
  - New host test: prefill 255, resample synthetic noise into an off-grid sub-rect with a wider stride, for both alpha layouts and every filter in use. Tech R1.
- **Done when:**
  - `fill_regression_test.dart` (host) and `crop_data_matrix` on API 36.1 pass with unchanged SHAs.
  - The stride test passes: every byte outside the sub-rect is 255.
  - A stride below `out_w*4` returns the error, not a write.
  - No other C function was added.
  - The `pubspec.lock` and Gradle diff is empty.

### - [x] FEAT-008-T05 — `PixelBuffer` fields, `RenderRequest.mode`, `CropRenderer` Fit branch
- **Implements:** FR-8, FR-9, FR-10, FR-11, FR-12, FR-13, FR-14, FR-15, FR-22 (renderer side), NFR-2 (one buffer), NFR-8 · **ADRs:** ADR-003, ADR-004, ADR-005
- **Depends on:** T04
- **Size:** M (0.4 d)
- **Scope:**
  - `PixelBuffer` and `NativePixelBuffer` gain `mode`, `contentRect`, `contentShare` and `hasBorders`, all additive. Every test fake that implements `PixelBuffer` gets them in the same PR (R6).
  - `RenderRequest.mode` defaults to `fill`.
  - Add the Fit branch in `CropRenderer._render`, following the tech section 3 pipeline steps 1 to 9. It asserts that `cropRect` is the whole image in Fit (otherwise `INTERNAL_ERROR`), samples on fw×fh, prefills 255 in Dart, makes one strided `resample`, maps through `d4.mapRectToRaw`, and sets the content `upscaleFactor`.
  - Add a debug-only resample call counter.
  - New renderer host tests use synthetic marked-edge sources.
- **Done when:** the renderer tests pass with:
  - AC-1.1 and AC-1.2 buffers W×H with the content rect as specified;
  - aspect error at most 0.5 px, and the marked edge pixels present in the output (FR-8);
  - every border byte equal to 255 and border alpha 255 (FR-9, FR-15);
  - exactly one `resample` call, and the sample computed on fw×fh (FR-10);
  - 8 EXIF orientations × landscape and portrait targets × odd leftovers putting borders on the correct axis with the image upright (FR-14, AC-1.4, R4);
  - a transparent PNG source giving `hasTransparency` true and an opaque source giving 3 channels (FR-11);
  - two renders with equal SHA (FR-12);
  - an equal-ratio Fit buffer whose SHA equals Fill at its initial crop, and 1001×1000 giving no border pixel (FR-13, AC-7.1, AC-7.2).

  The Fill SHA gate is still green.

### - [x] FEAT-008-T06 — NFR-3 pad exactness after JPEG (measured distance, OQ-T3)
- **Implements:** NFR-3, NFR-8 · **ADRs:** ADR-005
- **Depends on:** T05
- **Size:** S (0.15 d)
- **Scope:** new host test `fit_pad_exactness_test.dart`, following the tech section 8 "NFR-3 plan". Inputs are synthetic saturated noise and a hard red/black edge, in off-grid content rects with borders on each axis. They are encoded with `TurboJpegEncoder` at `qFloor` 40 and at 100, in 4:2:0 and 4:4:4, and decoded with `package:image`. Assert:
  1. buffer border bytes equal 255;
  2. a PNG round trip is exact;
  3. border pixels at Chebyshev distance ≥ D are at least 250 per channel.

  The test prints the smallest D that holds, as a number only.
- **Done when:** checks 1 and 2 pass, and check 3 passes at D = 8. If check 3 fails at 8, it passes at the measured D, D is recorded in the Test record, and G-N3 is raised with the orchestrator. Nothing forces 4:4:4 (R2).

### - [x] FEAT-008-T07 — `CropSession` / `CropController`: mode, `savedFill`, rotation, announcements
- **Implements:** FR-2, FR-3, FR-4, FR-5 (no `TargetSpec` field), FR-17 (no-op actions), FR-18 (`BordersAnnouncement`), FR-22, FR-30 (`ModeAnnouncement`), NFR-9 (state) · **ADRs:** ADR-001
- **Depends on:** T02, G0 (`/approve FEAT-008` 1.1 for AC-3.2)
- **Size:** M (0.5 d)
- **Scope:**
  - `CropSession` gains `mode`, `savedFill`, and the mode-aware `cropRect`, `upscaleFactor` and `fit`.
  - `CropController` gains `setMode`. It handles rotation in Fit and `start()`, following the tech section 5 table. Move, zoom, centre and reset do nothing in Fit. It emits `ModeAnnouncement` and `BordersAnnouncement`.
  - Controller and reducer tests.
- **Done when:** controller tests pass for:
  - a new pick, `end()` and a restart giving `fill` (AC-2.1, AC-2.3);
  - going back and a new W×H keeping Fit and recomputing the geometry (AC-2.4);
  - drag and zoom, then Fit, then Fill restoring an equal `CropState` (AC-3.1);
  - rotate in Fit, then Fill, giving `CropMath.initial` for the new turns (AC-3.2 as clarified in T01);
  - Fit `upscaleFactor = min(W/sw, H/sh)` (AC-6.2 gives 3.0);
  - 20 rapid toggles keeping the state;
  - each announcement emitted once per change.

  A privacy grep finds no `shared_preferences`, file write or log call that takes the mode under `lib/features/crop/`. `TargetSpec` and the preset types have no new field.

### - [x] FEAT-008-T08 — FEAT-018 metadata matrix Fit rows (allow-list, canary, NFR-3 on device)
- **Implements:** FR-35, FR-12 (device), FR-14 (device), NFR-3 (device), NFR-7 · **ADRs:** ADR-004
- **Depends on:** T05, T06 (and G-N3 if raised)
- **Size:** S (0.25 d)
- **Scope:** in `integration_test/metadata_matrix.dart`, `output()` gains a `mode` parameter. Add `fit:<name>:<fmt>` rows for the 4 file sources × JPEG and PNG, at a target whose ratio differs from the source. Add `fit-orient:orient_6_exif.jpg` and `orient_8` × 2 formats. Raise the minimum row count from 32 to 44 (tech section 8).
- **Done when:** `crop_data_matrix` passes on API 36.1 via `push_fixtures_driver` with:
  - every Fit output passing `checkFile`, `signatureHits` and `canaryHits`, with no PNG `bKGD` and no new JPEG marker (AC-11.1);
  - `hasBorders` asserted;
  - the NFR-3 check at the approved distance;
  - the `fit-orient` rows showing side borders on a landscape target, with the image upright;
  - two renders per row with equal SHA;
  - at least 44 rows;
  - a logcat scan with 0 hits.

  The output holds row IDs and PASS/FAIL only.

### - [x] FEAT-008-T09 — Dual-mode preset CI run (Fit failures fail CI) — gate G2, push P2
- **Implements:** FR-29, FR-27 (KB contract in both modes), AC-8.1, NFR-10 · **ADRs:** ADR-003
- **Depends on:** T08
- **Size:** S (0.15 d)
- **Scope:** `preset_fixture_run.dart` `run()` loops over `FitMode.values`. In Fit it passes `cropRect` = the whole image and `mode: fit`. It prints `FR-20 <form> <kind> <mode> -> <outcome>`, with forms shown as fixture IDs or `[FORM_NAME]`. The existing `engineReview` gate applies to both modes, one review per spec (OQ-T2). The planted-unreachable test still reports exactly one spec. Then run G2 and push **P2**.
- **Done when:**
  - On API 36.1, every spec ends inside W×H and the KB window, or with FEAT-004's normal failure, in both modes.
  - A planted Fit-only failure fails the run.
  - The planted-unreachable test reports one spec.
  - Local `flutter analyze` and `flutter test` are green.
  - P2 CI API 28 is green, with the Fill SHAs equal to the API 28 baseline, the Fit matrix rows passing and the dual-mode run passing (one re-run rule).
  - The CI step time is recorded in the Test record.

### - [x] FEAT-008-T10 — Design gate: tell the Product Owner, then one impeccable lean pass
- **Implements:** FR-37, inputs to FR-16 to FR-21, FR-23, FR-24 and FR-30 to FR-32, PRD OQ-8, OQ-12 · **ADRs:** —
- **Depends on:** T09 (G2). The Product Owner is told first, in chat, before any design work starts
- **Size:** S (0.25 d)
- **Scope:** one short impeccable pass in lean mode, on Material 3 and the Booth theme: no image comps, no reviewer subagents and one round only (CLAUDE.md, Budget). Output: `docs/features/FEAT-008-fill-fit-modes/design.md`, frontmatter `id: FEAT-008-DESIGN`, status `Proposed`. It covers:
  - the mode-control form and its placement;
  - the Fit canvas look (white borders, two-tone outline);
  - notice and form-rule line placement in the `_Panel` live region;
  - the combined confirmation dialog;
  - tools hidden in Fit;
  - the result-screen notice order;
  - 200% and RTL reflow;
  - final English labels and hints (OQ-8) and form-rule copy for the Product Owner to read (OQ-12, `[PLACEHOLDER: counsel]` if store text mentions borders);
  - the list of key-state screenshots for T20.

  No code changes.
- **Done when:** `design.md` exists with every item above, and its English strings fit the PRD section 8 key list (15 keys). The Product Owner accepts it (G3), and that acceptance is recorded in the Test record.

### - [x] FEAT-008-T11 — English ARB keys and banned-claim test extension
- **Implements:** FR-26, FR-28 (no "padding"), FR-32 (English), FR-31 (key), AC-10.2 · **ADRs:** ADR-001
- **Depends on:** T10 (G3)
- **Size:** S (0.25 d)
- **Scope:**
  - Add the 15 keys of PRD section 8 to `lib/l10n/app_en.arb`, worded as accepted in `design.md`. Each gets an `@` description and ICU placeholders (`percent`, `width`, `height`). Border axis words are physical. Run `flutter gen-l10n`.
  - Add the new keys to the banned-claim tests, following the `privacy_copy_test` and `preset_copy_test` pattern: banned words "compliant", "certified", "official", "approved", "guaranteed", "accepted", plus "padding" for the border keys.
  - **English only.** The six-locale presence check stays red locally until T12. Commit locally and push nothing.
- **Done when:**
  - `flutter gen-l10n` passes and the English banned-claim checks pass.
  - A planted "approved" value fails the check, and so does a planted "padding" in a border key.
  - No string concatenation is used for the new messages.
  - The only expected failure is the six-locale presence check.

### - [x] FEAT-008-T12 — Translate the keys (es, pt, hi, id, ar); the Product Owner runs `/l10n-translate`
- **Implements:** FR-32, FR-33, FR-26 (six ARBs), NFR-6, AC-10.1 · **ADRs:** —
- **Depends on:** T11
- **Size:** S (0.25 d; the Product Owner's run time comes on top)
- **Scope:** hand-off. The Product Owner types `/l10n-translate <lang>` for es (es-419), pt (pt-BR), hi, id and ar (MSA, Western digits), one language at a time, using only the vendored `localize-*` skills.
  - The reviewer brief carries the glossary (FR-33): "Fill = crops the edges; Fit = keeps the whole image and adds white borders". The blind back-translation must show both meanings, physical axis words, and nothing that implies form acceptance.
  - Only app strings go to the model.
  - Status is `AI-reviewed only`.
  - One commit with all six ARBs turns the T11 red green.
- **Done when:**
  - All 15 keys are in all six ARBs, with placeholders and ICU identical to English.
  - `untranslated_messages.json` lists none of them.
  - `docs/l10n/ai-review-log.md` has one entry per language, marked `AI-reviewed only`, with the glossary noted.
  - The six-locale presence and banned-claim tests pass.
  - `flutter test` is green locally.

### - [x] FEAT-008-T13 — Notice path: `Notice.bordersAdded`, `CompressionService`, `OutcomeLog` filter, log-sink test
- **Implements:** FR-24 (notice), FR-27, FR-28, FR-34, AC-8.2, AC-8.3, AC-11.3, NFR-7 · **ADRs:** ADR-003
- **Depends on:** T12, T05, G0 (`/approve FEAT-004`, `/approve FEAT-006`)
- **Size:** S (0.25 d)
- **Scope:**
  - Add `Notice.bordersAdded` and `OutcomeMessages.notice` with `noticeFitBorders`.
  - `CompressionService` reads `pixels.hasBorders` before `run` and adds the notice on success only.
  - `OutcomeLog` drops `bordersAdded` from `notices=`.
  - New log-sink test: capture every log sink for a full Fit run (crop, then compress, then the result notices). Assert that no mode, "fit", "border", percent, rect or geometry digits appear, and that only enumerated outcome codes do.
- **Done when:**
  - The log-sink test passes, and a planted log of the mode makes it fail.
  - A padded Fit JPEG shows both the byte-padding notice and the borders notice (AC-8.2).
  - The Fit export name matches `exactsize-<W>x<H>-<TOKEN>.<ext>` with no mode (AC-8.3).
  - A Fill run adds no `bordersAdded`.
  - The existing FEAT-004 and FEAT-007 suites pass.

### - [x] FEAT-008-T14 — Result screen: outline alpha 0.5, Fit result golden, notice order
- **Implements:** FR-23, FR-24, FR-25, AC-4.2, AC-4.3, NFR-4 (contrast) · **ADRs:** —
- **Depends on:** T13, G3
- **Size:** S (0.25 d)
- **Scope:**
  - Change the `spec_check_view.dart` hairline from `Booth.text` alpha 0.3 to 0.5 (OQ-T7).
  - Re-record the Fill result goldens.
  - Add a new Fit result golden made from a synthetic Fit file.
  - Add a widget test for the notice and caveat appearing before `ExportPanel`.
  - Add one FEAT-006 Fit fixture to the check tests.
  - No change to `checkSpec` or the headline.
- **Done when:**
  - The goldens pass.
  - A contrast assertion shows the outline on `Booth.plate` is at least 3:1.
  - The notice and caveat precede `ExportPanel`.
  - A Fit W×H output reads "Meets" with exactly three rows (AC-4.3).
  - The existing FEAT-006 tests pass.
  - The golden diff touches only result-screen goldens.

### - [x] FEAT-008-T15 — Crop canvas Fit paint (`CropCanvas`, `_CropPainter`, `CropPrint`)
- **Implements:** FR-16, FR-7 (physical in RTL), FR-17 (no handles or gestures), FR-31 (canvas label) · **ADRs:** ADR-001
- **Depends on:** T07, T11, G3
- **Size:** M (0.4 d)
- **Scope:** add the Fit paint path, following tech section 3 "Components" and `design.md`. With `fit != null`, the painter draws a white frame, then the whole image in the on-screen content rect through `paintPhoto`. The dim and the two-tone outline are unchanged, and there are no corner marks, gesture callbacks or handle semantics. The canvas label is `fitCropAreaLabel(W, H)` with borders and `fitSameShape` without.
- **Done when:**
  - Goldens pass for a light photo, a dark photo, an extreme ratio (`CropFrameLayout` unchanged) and RTL, with the same pixel positions as LTR.
  - The canvas updates on toggle, rotate and target change.
  - The semantics test shows no move or zoom actions and the correct label.
  - The Fill goldens are unchanged.

### - [x] FEAT-008-T16 — Crop screen: mode control, notices, tools hidden, a11y
- **Implements:** FR-1, FR-5 (preset row), FR-13 (same-shape note), FR-17, FR-18, FR-19, FR-30, FR-31, NFR-4, AC-2.5, AC-3.3, AC-4.1, AC-5.1, AC-5.3, AC-9.1 to AC-9.3 · **ADRs:** ADR-001
- **Depends on:** T15
- **Size:** M (0.5 d)
- **Scope:**
  - `CropScreen` and `_Panel` get the two-segment control from `design.md`, with text labels, hints, 48 dp targets and a selected state.
  - The Fit notices (`fitBordersSides` / `fitBordersTopBottom` with `percent` in isolates, and `fitFormRuleNote`) appear in the live region.
  - `fitSameShape` shows when there are no borders.
  - The tool groups, Centre and Reset are hidden in Fit (OQ-T1). Rotate stays.
  - One polite announcement per change.
- **Done when:** the widget, semantics and a11y tests pass:
  - exactly 2 options, and grep finds no non-uniform scale call (FR-1);
  - "<form> · <kind>" and the five values are unchanged after toggling (AC-2.5);
  - the notice and rule line appear only in Fit with borders (AC-5.1, AC-5.3), and the same-shape note appears with none;
  - the tools are hidden in Fit;
  - `androidTapTargetGuideline` and the text-contrast guideline pass;
  - the announcement is captured once per change;
  - at 360×640 and 200% text in en, ar and hi, nothing clips and the control mirrors in RTL.

### - [x] FEAT-008-T17 — Combined Continue confirmation and debounce
- **Implements:** FR-21, FR-22 (notice), NFR-9, AC-6.1 to AC-6.3 · **ADRs:** —
- **Depends on:** T16
- **Size:** S (0.25 d)
- **Scope:** `_continue` collects the reasons: `small` (`FitMath.smallShare`) and a strong enlargement on the content scale. One dialog lists every reason, uses `fitSmallConfirm` and FEAT-002's existing strings, and has one "Continue anyway". `_busy` debounces double taps. Fit is never blocked.
- **Done when:**
  - Dialog tests pass for each reason alone and both together. AC-6.2 shows 2% and 3.0× in one dialog with one action.
  - AC-6.3 gives an output of exactly 1000×10.
  - With no reason, no dialog shows.
  - A double tap on Continue triggers one render (the debug counter equals 1).
  - The widget test with 20 toggles followed by a double tap passes.

### - [x] FEAT-008-T18 — Preset background line (Should) — gate G4, push P3
- **Implements:** FR-20, AC-5.2 · **ADRs:** —
- **Depends on:** T16
- **Size:** S (0.25 d)
- **Scope:**
  - Move `_applied` from `preset_row.dart` to a shared presets-domain `appliedSpec(...)`. `PresetRow` behaviour stays unchanged.
  - `openCropStep` passes `backgroundRule: bool` into `CropScreen`.
  - `fitPresetBackgroundNote` replaces `fitFormRuleNote` when the rule is set and there are borders.
  - The test fixture is a Test Form `[FORM_NAME]` carrying `background`.
  - Then run G4 and push **P3**.
  - Cut first if effort runs over (tech R13). If cut, the generic line stays and this task is ticked as "cut by the Product Owner".
- **Done when:**
  - The widget test passes: the stronger line shows with the preset in Fit with borders, the generic line shows without the preset, and neither shows in Fill.
  - The existing `PresetRow` tests pass.
  - Local `flutter analyze` and `flutter test` are green.
  - P3 CI is green (one re-run rule).

### - [x] FEAT-008-T19 — 24 MP Fit memory check, offline row, dependency diff, toggle timing
- **Implements:** NFR-2, NFR-9, NFR-10, FR-36, NFR-5, NFR-1 (information), AC-11.2, tech R8, R10 · **ADRs:** ADR-003
- **Depends on:** T18 (G4)
- **Size:** S (0.3 d)
- **Scope:**
  - **Memory:** add a `fit-24mp` row to `crop_data_matrix`. A synthetic source is generated at runtime (not committed) and rendered in Fit to a 24 MP target with borders. The row runs on API 36.1 locally (`-memory 2048`) and on API 28 in CI at P4. It records peak PSS from `dumpsys meminfo` as a number only, and the Dart `fillRange` time. If the fill takes more than 100 ms, the R10 `memset` fallback is raised as an open item (no unplanned C change).
  - **Offline:** add the FEAT-016 offline matrix row "Crop with Fit" in airplane mode.
  - **Dependencies:** `git diff --stat <commit before T02> -- pubspec.yaml pubspec.lock android/**/build.gradle* android/app/src/main/AndroidManifest.xml` is empty, and the import-ban test passes.
  - **Timing:** one profile trace of a toggle on API 36.1, for information.
- **Done when:**
  - The `fit-24mp` row ends in success, `IMAGE_TOO_LARGE` or `OUT_OF_MEMORY_HANDLED`, with no crash or ANR, on API 36.1 and then on API 28 (at P4).
  - Peak PSS is recorded against the 350 MB budget.
  - The airplane row passes with no network wait.
  - The diff is empty.
  - The toggle median is recorded. Over 300 ms is only noted, as best effort.
  - Everything is recorded in the Test record.

### - [x] FEAT-008-T20 — G-final: key-state screenshots, closing checks — push P4
- **Implements:** FR-37 (verification), FR-16, FR-18, FR-21, FR-24 (visual), NFR-4, NFR-6 · **ADRs:** —
- **Depends on:** T19
- **Size:** S (0.1 d)
- **Scope:**
  - One emulator screenshot per key state from tech section 13, on a debug build in English with a synthetic image: Fill; Fit with side borders; Fit top/bottom with the small-share dialog; same shape; result with the borders notice.
  - Save them under `build/feat008_gfinal/`. Do not commit them.
  - Delete the synthetic image from the device afterwards.
  - Local `flutter analyze` and `flutter test`, then push **P4**.
  - One `docs/CHANGELOG.md` line per task.
  - Tell the Product Owner that G0's `/approve FEAT-002 implemented`, `/approve FEAT-004 implemented` and `/approve FEAT-006 implemented` can now be typed.
- **Done when:**
  - The five screenshots show the states with nothing clipped, and the Product Owner accepts them.
  - P4 CI is green, including the API 28 `fit-24mp` row (one re-run rule).
  - The Test record is complete.
  - The Product Owner accepts the Open items.

## Effort reconciliation
| Tech Effort line | Tech days | Tasks | Task days |
|---|---|---|---|
| `FitMath` + table tests | 0.5 | T02 M | 0.5 |
| Stride, bindings, fields, renderer, SHA gate, pad-exactness, determinism | 1.0 | T03 0.2, T04 0.25, T05 0.4, T06 0.15 | 1.0 |
| Controller | 0.5 | T07 M | 0.5 |
| Crop screen with the lean design pass | 1.5 | T10 0.25, T15 0.4, T16 0.5, T17 0.25, T20 0.1 | 1.5 |
| Notice path, outline alpha, goldens | 0.5 | T13 0.25, T14 0.25 | 0.5 |
| FR-20 (Should) | 0.25 | T18 | 0.25 |
| Strings, translations, review | 0.5 | T11 0.25, T12 0.25 | 0.5 |
| FEAT-018 rows, dual-mode run, offline row, banned-claim tests | 0.5 | T08 0.25, T09 0.15, T19 offline 0.05, T01 docs 0.05 (not in tech) | 0.5 |
| 24 MP memory, API 28 pass | 0.25 | T19 0.25 | 0.25 |
| **Total** | **5.5 d ≈ 1.1 pw** | 20 tasks | **5.5 d ≈ 1.1 pw** |

The banned-claim extension sits inside T11, and T01 takes its place in the table. Not counted: Product Owner review time, `/l10n-translate` time, CI wall time. Tight tasks: T05 (renderer plus orientation table), T16 (control plus a11y at 200% and RTL).

## Traceability
| Requirement | Tasks | Notes |
|---|---|---|
| FR-1 | T02, T16 | |
| FR-2 | T01, T03, T04, T07 | Fill SHA gate is recorded before the stride change |
| FR-3 | T07, T13 | |
| FR-4 | T07 | |
| FR-5 | T07, T16 | |
| FR-6 | T02 | |
| FR-7 | T02, T15 | |
| FR-8 | T05 | |
| FR-9 | T04, T05 | |
| FR-10 | T01, T04, T05 | |
| FR-11 | T01, T05 | |
| FR-12 | T02, T05, T08 | |
| FR-13 | T02, T05, T16 | |
| FR-14 | T05, T08 | |
| FR-15 | T05 | |
| FR-16 | T15, T20 | |
| FR-17 | T07, T15, T16 | |
| FR-18 | T07, T16, T20 | |
| FR-19 | T16 | |
| FR-20 | T18 | Should; cut first |
| FR-21 | T02, T17, T20 | |
| FR-22 | T01, T05, T07, T17 | |
| FR-23 | T01, T14 | |
| FR-24 | T01, T13, T14, T20 | |
| FR-25 | T14 | |
| FR-26 | T11, T12 | |
| FR-27 | T09, T13 | |
| FR-28 | T11, T13 | |
| FR-29 | T09 | Should; Fit failures fail CI (OQ-T2) |
| FR-30 | T07, T16 | |
| FR-31 | T11, T15, T16 | |
| FR-32 | T11, T12 | |
| FR-33 | T12 | Should |
| FR-34 | T01, T02, T13 | Log-sink test in T13 |
| FR-35 | T08 | |
| FR-36 | T19 | |
| FR-37 | T10, T20 | |
| NFR-1 | T19 | Information only |
| NFR-2 | T05, T19 | |
| NFR-3 | T04, T06, T08 | Distance per G-N3 |
| NFR-4 | T14, T16, T20 | |
| NFR-5 | T19 | |
| NFR-6 | T12, T20 | `AI-reviewed only` |
| NFR-7 | T08, T13, T19 | Every task: synthetic data only |
| NFR-8 | T02, T03, T05, T06 | |
| NFR-9 | T02, T07, T17, T19 | |
| NFR-10 | T03, T09, T19 | API 28 runs in CI at P1, P2 and P4 |

**Untraced (no task covers it fully):**
- AC-11.3 "no crash report holds one": R1 has no crash SDK, so the log-sink test and logcat cover everything that can be checked.
- NFR-1 300 ms toggle and the FEAT-002 NFR-1 render time are information only (best effort), not a gate.
- TalkBack speech is covered by semantics tests only. No manual TalkBack run is planned.
- The PRD section 3 goal "Fit exports inside W×H and the KB range in at least 99%" is checked by the T09 run over presets and fixtures only, not over real user images.

## Open items
1. **Release placement versus `main` (G-R).** No feature flag is planned (none is needed if the code waits). If FEAT-008 leaves R1 but its code merges to `main` before the R1 release build, it ships in R1 anyway. The Product Owner either starts T02 after the R1 release build is cut, or keeps FEAT-008 in R1.
2. **G0 blocks all code.** Re-opening FEAT-008 for AC-3.2 means T02 cannot start until `/approve FEAT-008` (1.1) is typed.
3. **T11 to T12 local red.** The six-locale presence check stays red until T12. Nothing is pushed in between.
4. **NFR-3 distance** may change through G-N3 (tech R2).
5. **CI emulator RAM for API 28** is not confirmed to be 2 GB [Assumption]. T19 records it. If it is larger, the API 28 memory row is noted as not representative.
6. **API 28 flake rule:** one re-run per push, then stop and report.
7. **R10 prefill time (T19).** The Dart `fillRange` prefill of a 24 MP RGBA buffer takes over 100 ms: median 277 ms on the Realme phone (API 36, arm64, profile build) and 126 ms on the API 36.1 emulator (debug build). The render still completes (1.6 s on the phone, profile build), and NFR-2 memory holds. The planned fallback is a `memset` in es_codec. No C change was made. The Product Owner decides whether to schedule it.
8. **T19 device (Product Owner, 2026-12-04).** Starting the local emulator restarts this laptop, so T19's remaining device runs and T20 use the connected phone (868ac42e, API 36) instead of API 36.1 `-memory 2048`. The `fit-24mp` and airplane rows had already passed on the emulator. The phone's PSS is not from a 2 GB device profile.

## Test record
_Filled in by T03 to T20 with the date, the device or CI run, and the result. Use row IDs, hashes and numbers only: no image content, log lines, geometry of user images or personal data. Use `[PLACEHOLDER]` for anything sensitive._

| Date | Task | Check | Device / run | Result |
|---|---|---|---|---|
| 2026-12-04 | T03 | Fill SHA-256 baseline recorded with unchanged code (gate G1). Host: 17 cases in `fill_regression_test.dart` (package:image decode, then the renderer's Fill steps: initial crop, strided `resample`, `orient`, `finishAlpha`; 8 EXIF transforms, manual turns, upscale, alpha, charts). Device: 19 rows in `integration_test/fill_sha_rows.dart` through the real `CropRenderer`, run in `crop_data_matrix` (50 tests pass). Device keys carry the ABI (`api36-android_arm64`), because stb output could differ by CPU [Hypothesis]; the three PNG rows that need no sampled decode hash the same on host x64 and phone arm64. Planted one-digit change: host test fails; device test checks it in-run. Full host suite 981 pass, analyze clean, no change under `lib/` | host Windows x64; Realme phone API 36 (synthetic fixtures, app uninstalled) | PASS (G1 local) |
| 2026-12-04 | T03 / T04 | P1 CI run 47302799827 green on the first try (build, analyze, test incl. `FILL-SHA host PASS` on Linux, tree shaking, API 28). API 28 printed 19 `FILL-SHA api28-android_x64` lines; added to the baseline and marked recorded. The JPEG and PNG rows equal the phone's; the 3 HEIC rows differ (platform decoder) | CI API 28 | PASS (G1) |
| 2026-12-04 | T04 | `es_resample` gains `out_stride` (error below `out_w*4`); Dart `resample(outStride:)`, null = tight; bindings regenerated with `tool/ffigen.dart` (one `Int32` added, no other function). New `test/es_resample_stride_test.dart`: 5 off-grid sub-rects × both alpha layouts × both filters keep every outside byte 255; wide stride equals the tight content; a short stride throws and writes nothing. Fill SHAs unchanged: host PASS, phone `crop_data_matrix` 50 tests, `FILL-SHA api36-android_arm64 PASS`. No lock or Gradle change | host; Realme phone API 36 | PASS |
| 2026-12-04 | T05 | `PixelBuffer`/`NativePixelBuffer`/`TestPixels` gain `mode`, `contentRect`, `contentShare`, `hasBorders`; `RenderRequest.mode`. Render geometry and the one resample moved into `render_plan.dart` (`RenderPlan.of`, `composeInto`, debug resample counter) so the host runs the worker's own code. New `crop_render_fit_test.dart` (11 tests): AC-1.1, AC-1.2, aspect ≤ 0.5 px and marked edges, 8 EXIF × 3 targets with borders on the right axis and upright, manual turn, alpha kept with white opaque borders, 3 channels when opaque, determinism, equal-ratio Fit SHA = Fill, AC-7.2 no border, non-whole rect refused, one resample. Fill SHA gate green (host, phone) | host; Realme phone API 36 | PASS |
| 2026-12-04 | T06 | `fit_pad_exactness_test.dart`: buffer borders exactly 255 and PNG round trip exact (pass). JPEG at q 40 and 100: smallest distance that holds is **15 px for 4:2:0, 7 px for 4:4:4** (16×16 and 8×8 JPEG blocks), above the PRD's 8 px. The test asserts the measured 15 (`test_support/fit_nfr3.dart`). **Gate G-N3 raised:** FEAT-008 PRD minor bump proposed to the Product Owner | host | PASS at D = 15; G-N3 open |
| 2026-12-04 | T07 | `CropSession` gains `mode`, `savedFill`, mode-aware `cropRect`, `upscaleFactor`, `fit`; `CropController.setMode`, Fit rotation, no-op move/zoom/centre/reset/gestures, `ModeAnnouncement`, `BordersAnnouncement` (text arrives with T11 strings; nothing emits them on screen before T16). `crop_controller_fit_test.dart` 12 tests: AC-2.1, 2.3, 2.4, 3.1, 3.2, Fit rect, AC-6.2 3.0×, FR-17, 20 toggles, one announcement per change, redacted text, no persistence and no new spec field | host | PASS |
| 2026-12-04 | T08 | `metadata_matrix.dart`: `output()` takes `mode` and `target`; 8 `fit:` rows (4 sources × JPEG, PNG at 120×160) and 4 `fit-orient:` rows (EXIF 6 and 8 at 240×80, side borders at x = 60, image upright). Every Fit row: `checkFile`, `signatureHits`, `canaryHits` clean, no PNG `bKGD`, `hasBorders`, two renders with equal SHA, borders ≥ 250 beyond the approved 15 px in JPEG and exactly 255 in PNG (FEAT-008 1.2 NFR-3). `crop_data_matrix` 50 tests pass, rows = 44, `FILL-SHA api36-android_arm64 PASS`, logcat scan 0 canary hits | Realme phone API 36 (synthetic fixtures, app uninstalled) | PASS |
| 2026-12-04 | T09 | `preset_fixture_run.dart` runs every spec in Fill and Fit (Fit: whole image, `mode: fit`) and prints `FR-20 <form> <kind> <mode> -> <outcome>`; one `engineReview` covers both modes (OQ-T2). Phone: 64 READY lines, the one reviewed spec TOO_DEGRADED in both modes, no unreviewed failure; a planted Fit-only failure is reported for every fixture spec; the planted unreachable spec is reported once (both modes on one line). 4 tests pass, 41 s test time, 82 s with the build. Local analyze clean, host suite 1012 pass | Realme phone API 36 (app uninstalled) | PASS (G2 local) |
| 2026-12-04 | T09 | P2 CI run 47312828242 green on the first try: build, analyze, test (`FILL-SHA host PASS`), tree shaking, API 28: `FILL-SHA api28-android_x64 PASS`, 12 Fit metadata rows PASS (rows = 44), dual-mode preset run passes (only the reviewed spec fails in both modes; planted Fit-only and unreachable checks pass). API 28 emulator step 12 min 53 s | CI API 28 | PASS (G2) |
| 2026-12-04 | T10 | `design.md` (FEAT-008-DESIGN 0.1): lean impeccable pass, booth world kept; mode control first in the panel (M3 segmented, Fill/Fit plus visible hint), Fit canvas white paper with the two-tone outline, notices and plain form-rule line, rotate-only plate in Fit, one combined dialog, result notice order and outline 0.5, 200% and RTL, 15 final English keys, OQ-12 copy, six T20 key states. **Product Owner accepted it in chat (gate G3), including all six listed decisions** | chat | PASS (G3) |
| 2026-12-04 | T11 | 15 English keys in `app_en.arb` as accepted in `design.md`, each with an `@` description (Fill/Fit glossary on the label keys, physical axis words, no "padding"); `percent` is a formatted String with its sign like `cropAreaState`, `width`/`height` formatted Strings. `flutter gen-l10n` passes; `docs/l10n/untranslated_messages.json` lists the 15 keys for ar, es, hi, id, pt. New `feat008_copy_test.dart` (4 tests): descriptions, banned claims and "padding" (planted "approved" and planted "padding" both caught), placeholders equal the ICU set with no digits in text, physical axis words, labels. Full host suite 1016 pass, analyze clean. No locale presence test went red (none covers these keys yet) | host | PASS |
| 2026-12-04 | T12 | Product Owner ran `/l10n-translate` es, pt, hi, id, ar. 15 keys per language, each with two blind reviews (Claude Sonnet, then Claude Haiku), logged in `docs/l10n/ai-review-log.md` as AI-reviewed only. Mode names chosen per language after reviews (the English "Fill" read as filling in a form or looked like "Fit"): es Cubrir/Ajustar, pt Cobrir/Ajustar, hi क्रॉप/पूरी इमेज, id Pangkas Tepi/Gambar Utuh, ar ملء الإطار/الصورة الكاملة; the FEAT-015 `suggestFill`/`suggestFillCaveat` strings in es, pt, hi, id follow the new names. White borders are "margins" where the language's word for the photo's edges would clash. Fixes after review: es 7, pt 4, hi 9, id 10, ar 13. Open lists empty. `untranslated_messages.json` empty; new six-locale presence test in `feat008_copy_test.dart`; host suite 1017 pass, analyze clean | host | PASS |
| 2026-12-04 | T13 | `Notice.bordersAdded` with `noticeFitBorders`; `CompressionService` reads `pixels.hasBorders` before `run` (the runner frees the pixels) and adds the notice on success only; `OutcomeLog` never logs it (with `qualityLowered`). `noticeOrder` gains it after `qualityLowered` (icon and goldens in T14). New `fit_notice_log_sink_test.dart` (6 tests): a Fit run (renderer-shaped buffer, crop log, compression in JPEG and PNG, notice text) logs only enum lines through the wrapper, crop and debugPrint sinks, with no mode, border, percent or digit; a planted mode line is caught; AC-8.2 padded Fit JPEG shows paddingAdded and bordersAdded and logs only paddingAdded; Fill and same-shape Fit add no bordersAdded; a failed Fit run carries none; AC-8.3 export name has no mode. Full host suite 1023 pass (FEAT-004 and FEAT-007 suites included), analyze clean | host | PASS |
| 2026-12-04 | T14 | `spec_check_view.dart`: preview hairline `previewOutline` = `Booth.text` alpha 0.5 (OQ-T7), outside the image; `bordersAdded` gets icon `border_outer`; `checkSpec` and the headline unchanged. `result_screen_check_a11y_test.dart` gains a Fit state (synthetic white-bordered picture, notices bordersAdded and paddingAdded): "Matches your target" with exactly three rows (AC-4.3), the borders notice before the padding notice and both it and the caveat above `ExportPanel`, text contrast guideline; contrast test: outline on `Booth.plate` at least 3:1. Goldens re-recorded with `--update-goldens`: check_{en,ar}_{matches,matchesPng}, check_{en,hi}_font200, result_{en,ar}_ready (the outline), plus new check_{en,ar}_fit; no other golden changed. Full host suite 1027 pass, analyze clean | host | PASS |
| 2026-12-04 | T15 | `CropCanvas`, `_CropPainter`, `CropPrint` take `FitLayout? fit`; new `paintFit` paints the frame white and the whole oriented image into the on-screen content rect through `paintPhoto`; dim and two-tone outline unchanged; in Fit no corner marks, no `GestureDetector`, no handle labels. Crop screen: canvas label `fitCropAreaLabel(W, H)` with borders and `fitSameShape` without, no custom move/zoom actions in Fit, `fit` passed to canvas and print. `CropMessages` gains `fitAreaLabel`, `fitBorders`, `bordersText`, `fitSmall`, `modeSelected`; `ModeAnnouncement`/`BordersAnnouncement` now render text (the T07 placeholder is gone). New `crop_canvas_fit_test.dart` (10 tests): goldens canvas_fill_light (first crop-canvas golden; Fill paint unchanged in code), canvas_fit_light (side borders), canvas_fit_dark (top/bottom), canvas_fit_extreme (1000×10, frame layout unchanged); RTL pixels equal LTR; white paper at the border positions; no handles or gestures in Fit; on the screen: Fit label, no custom actions, live update on toggle and rotate (same-shape label after the turn); target change repaints; the print shows the Fit paper. Full host suite 1037 pass, analyze clean | host | PASS |
| 2026-12-04 | T16 | `_Panel` gains `_ModeControl` (`SegmentedButton<FitMode>`, Fill `crop` / Fit `fit_screen` icons, text labels, hint tooltips, 48 dp, check mark on the selected segment, group label `fitModeGroupLabel`) as the first item, then the selected mode's hint line. Live region adds the borders notice (`border_outer`) or `fitSameShape` (`info_outline`); the form-rule line (`rule` icon) sits outside the live region, only in Fit with borders. In Fit, zoom, move, Centre and Reset are not built; rotate stays. New `crop_screen_fit_test.dart` (9 tests): exactly 2 segments and no `BoxFit.fill`/non-uniform scale in `lib/features/crop` (FR-1); Fill hint and all tools vs Fit hint, notice, rule line, rotate only; same shape shows the note without notice or rule line (FR-13); 4 toggles keep the target and source (AC-2.5: the crop controller has no write path to the target step, so the preset row is not reachable from a toggle); one `fitModeSelected*` and one borders announcement per change, none on re-tap (FR-30); `androidTapTargetGuideline` and `textContrastGuideline` pass in Fit; en, ar, hi at 360×640 and 200% text: no exception, Fill first in reading order (mirrored in ar), rule line reachable by scroll. Two T24 tests in `crop_screen_test.dart` now scroll to Continue first (the mode control sits above the notices per design.md; the panel scrolls). Full host suite 1046 pass, analyze clean | host | PASS |
| 2026-12-04 | T17 | `_continue` collects the reasons in order: `fitSmall` when `FitLayout.small`, then `confirmEnlarge` when the (content-scale) factor is above 2.0; one scrollable `AlertDialog` with one paragraph per reason and the existing Choose another / Continue anyway pair; Fit is never blocked; the existing `_busy` guard debounces. New `crop_continue_fit_test.dart` (7 tests): AC-6.1 small alone (300×23, 8%); enlargement alone in Fit (100×90 to 300×300, factor 3.0, share 90%, no small line); AC-6.2 2×100 to 300×300: 6×300, 2% and factor 3.0 in one dialog, small first, one Continue anyway, both choices work (FEAT-002's factor format `#,##0.#` prints 3.0 as "3×"; the value is asserted on the session); AC-6.3 4:3 to 1000×10: 1%, confirms, render request Fit 1000×10, output 1000×10; no reason: no dialog, one render; double tap: one render (render log length 1); 20 toggles then a double tap: no exception, one render in Fill. Host `crop_render_fit_test.dart` gains AC-6.3: 400×300 to 1000×10 gives exactly 1000×10 bytes, content 13×10, 1%, white side columns, one resample. Full host suite 1054 pass, analyze clean | host | PASS |
| 2026-12-04 | T18 | `PresetRow._applied` moved to the shared presets-domain `appliedSpec(picked, input, forms)` (PresetRow unchanged; its tests pass). New `presetBackgroundRuleProvider` (applied spec still matching the five values carries `BackgroundNote`); the target route passes it through `openCropStep(..., backgroundRule:)` into `CropScreen`; `app_flow.dart` still never names `targetFormProvider`. In Fit with borders the rule line reads `fitPresetBackgroundNote` instead of `fitFormRuleNote`. Tests: `preset_background_rule_test.dart` (3: `appliedSpec` null without pick, pair while matching, null after an edit or unknown id; the flag is true for Test Form A photo (`background`), false for its signature spec, Test Form B photo, after an edit, and while the library fails); `crop_screen_fit_test.dart` +3 (stronger line with the rule in Fit with borders, generic line without, neither in Fill or without borders); `app_flow_test.dart` +2 (the target step's Continue hands true and false to `CropScreen.backgroundRule`). G4 local: full host suite 1062 pass, analyze clean | host | PASS |
| 2026-12-04 | T18 / G4 | P3 CI. Run 47333513552 (3162e93): API 28 `crop_screen` "Continue renders the fixture" failed for real: the mode control pushes Continue below the fold and the device test tapped without scrolling. Fix 9cc2503 (`ensureVisible`); `crop_data_matrix` 50/50 on the Realme phone (API 36, test build uninstalled). Run 47335958809 attempt 1: crop matrix 50/50 on API 28, but `pick_share_test` warm shares (first screen not up yet) and `export_bridge_test` share copies (driver did not answer in 30 s) failed; no change since P2 in `android/`, `export/`, `pick/` or `test_driver/`, so treated as flakes. Attempt 2 (one re-run rule): all three jobs green | CI API 28 | PASS |
| 2026-12-04 | T19 | **Memory:** new `fit_24mp_row.dart` (group `fit_24mp` in `crop_data_matrix`): a synthetic 1200×1600 JPEG made at runtime, rendered in Fit to 6000×4000 (side borders), outcome plus numbers only. API 36.1 emulator (`-memory 2048`, debug): success, render 4.0 s, peak PSS 260 MB (host `dumpsys meminfo` polling, 11 samples), `fillRange` median 126 ms. Realme phone (API 36, arm64): profile build success, render 1.6 s, in-app peak RSS +95 MB over an ~87 MB baseline, sampled peak PSS 191 MB, `fillRange` 277 ms; debug build 381 MB sampled PSS, including debug-VM overhead and the 96 MB benchmark buffer allocated after the render. Within the 350 MB budget in the profile build. `fillRange` > 100 ms raised as Open item 7. The API 28 run comes at P4 (CI emulator `ram-size: 2048M`, so Open item 5 holds). **Offline:** new `offline_test.dart` row "crop with Fit" (600×800 to 400×300, borders, JPEG with `bordersAdded`, < 10 s); `tool/run_offline_test.sh` on the API 36.1 emulator in airplane mode: 7 pass, airplane mode restored. **Dependencies:** `git diff d996d53~1 -- pubspec.yaml pubspec.lock android/**/build.gradle* AndroidManifest.xml` is empty; `target_privacy_test.dart` (import bans) passes. **Timing:** new `fit_toggle_timing.dart` (profile, 20 toggles, engine frame timings; `watchPerformance` cannot reach the VM service on the phone): first frame showing the new mode median 72 ms, max 94 ms; settled after the segment animation median 685 ms; build p90 23 ms, raster p90 6 ms. Within the 300 ms budget. The emulator restarts the laptop, so the remaining runs moved to the phone (Open item 8); test builds were uninstalled after each run | API 36.1 emulator, Realme API 36 | PASS (Open item 7) |
| 2026-12-04 | T20 | Key-state screenshots: new harness `integration_test/feat008_gfinal_demo.dart` (manual, not in CI; painted synthetic pictures; nothing rendered, saved or shared), run through `push_fixtures_driver` on the Realme phone (API 36, debug, English; Open item 8). Five shots in `build/feat008_gfinal/` (not committed): 1 Fill (400×300 from 3:4); 2 Fit with side borders (notice 56%, rule line, rotate only); 3 Fit top/bottom with the small-share dialog (4000×300 to 300×300, 8%); 4 same shape (note, no rule line); 5 result with the borders notice (scrolled into view). Nothing clipped; in 1 and 2 Continue sits partly below the fold and the panel scrolls (design.md). The dialog keeps the shipped FEAT-002 `AlertDialog` look. Test build uninstalled, pushed fixtures deleted from the device. Local `flutter analyze` clean, `flutter test` 1062 pass. Waiting: Product Owner acceptance of the shots and the Open items, then push P4 | Realme API 36 | Pending PO |
| 2026-12-04 | T20 | Product Owner: the dialog in shot 3 looked too basic. Lean impeccable polish: new `BoothDialog` in `lib/ui/booth.dart`, used by both crop-step dialogs. Plate-maroon card; each reason a row with its notice icon; stacked full-width keys, with Choose another as the pale key and Continue anyway outlined; no amber (`design.md` 0.2). Tests: `crop_continue_fit_test.dart` +3 (booth colours, icons, order, keys at least 48 dp and not amber, tap-target and contrast guidelines; ar and hi at 360×640 and 200% with both reasons: no overflow, Continue anyway works); the T25 error test now counts any button kind. Host suite 1065 pass, analyze clean. All five shots retaken on the Realme phone; test build and fixtures removed | Realme API 36 | Pending PO |
| 2026-12-04 | T20 / P4 | Run 47352456519 (08e69d2). FEAT-008 rows green on API 28 both attempts: `fit-24mp` success (attempt 1: render 171 ms, peak RSS +138 MB, `fillRange` 55 ms; attempt 2: 123 ms, +288 MB, 36 ms), `crop_data_matrix` 51/51; analyze, host tests, build and tree shaking green. Integration job red both attempts on tests outside FEAT-008: `pick_share_test` warm shares (`PickView` not found right after `app.main`) and `export_bridge_test` (driver did not answer: the revoked run in attempt 1, setup storage grant in attempt 2; the step times out with exit 124). No change since P2 in `pick/`, `export/`, `android/` or `test_driver/`; the same pair flaked in P3 attempt 1. One-re-run rule used: stopped and reported to the Product Owner. T20 not ticked | CI API 28 | FAIL (outside FEAT-008) |
| 2026-12-04 | T20 / P4b | Product Owner chose to harden the device tests. Root cause of the export failures: `export_driver` and `share_intent_driver` read a request with `cat; rm` in one shell call, so a request written in between was deleted unread ("driver did not answer"). Fixed with an atomic `mv` take in the drivers and write-then-rename in the tests; `pick_share_test` waits for the first screen (7a151ac). Run 47364269895: all three jobs green on the first attempt; API 28 `fit-24mp` success (render 196 ms, peak RSS +285 MB, `fillRange` 71 ms), crop matrix green, export suites green. The `pick_share_test` [E] in the log comes from the second test instance that the driver's cold-start share launches (it lands on the target step); the driver-connected instance passed 2/2, and the same noise appears in earlier green runs | CI API 28 | PASS |

## Instructions for Claude Code
- Before starting a task, read `prd.md`, `tech.md`, ADR-003, ADR-004 and ADR-005.
- Implement only the current task, in order. When done, tick its checkbox, commit, and add a line to `docs/CHANGELOG.md`. Push only at P1 (T03), P2 (T09), P3 (T18) and P4 (T20), after local `flutter analyze` and `flutter test`.
- Stop at every failing gate and report to the Product Owner. T02 waits for G0 and G-R. T04 waits for G1. T11 and the UI tasks wait for G3.
- Before T10, tell the Product Owner and start no crop-screen or result-screen UI work.
- No new package, Gradle dependency, permission, network call, C function (except the `out_stride` argument), persisted state or counter. Never loosen the Fill SHA gate, the banned-claim lists or the FEAT-018 allow-lists.
- Translations go only through `/l10n-translate <lang>`, typed by the Product Owner, with status `AI-reviewed only`.
- Never log or print the mode, content rect, share, percent or border geometry. Use synthetic images and `[PLACEHOLDER]` values only.
- Never set a PRD, tech or tasks status to Approved, Rejected or Implemented.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve) |
