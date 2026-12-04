---
id: FEAT-015-TASKS
title: Over-compression guard and honest "can't reach this size" message — Implementation Tasks
status: Approved
version: 1.0
updated: 2026-12-01
links: [FEAT-015, FEAT-015-TECH, FEAT-002, FEAT-004, FEAT-005, FEAT-006, FEAT-007, FEAT-008, FEAT-016, FEAT-019, ROADMAP, ADR-001, ADR-002, ADR-003]
---

# FEAT-015 — Implementation Tasks

Milestone: R1 Phase B (roadmap row; tech re-estimate about 1.7 pw). Work top to bottom, one task at a time.

Sizes: **XS** < 0.1 d, **S** ≈ 0.25 d or less, **M** ≈ 0.5 d, **L** ≈ 0.75 d (still one PR, ≤ 1 day). Files, contracts and test names are in tech sections 2 to 8. Tasks point to those sections instead of repeating them.

**Decisions used:** PRD 1.0: OQ-1 to OQ-12 at their recommendations (Fit → Fill only, no export-anyway, soft band as a Should with `qWarn` 60, no per-kind floor or tips, no mode probe, reword `TOO_DEGRADED`, omit the number if `closestBytes` is not the floor size, text-only size advice, one-tap switch with no dialog, 1.2 pw accepted, one photo tip, compliance review still open). Tech 1.0: OQ-T1 (`qualityLowered` filtered from logs), OQ-T2 (`probeTimeBox` 8 s, tuned in T12), OQ-T3 (keep the `jpegWouldFit` gate, measure its miss rate), OQ-T4 (Back to crop keeps the tried list). No new ADR (ADR-008 stays free unless gate G-D fails). No new package, Gradle dependency, permission or network call.

**Test devices and pushes:**
- Local device runs use the emulator **Medium_Phone_API_36.1** (`-memory 2048`). Run `adb devices` first. Start the emulator only if none is listed, and never kill it (CLAUDE.md, Budget).
- **API 28 runs only in CI**, through the integration files the existing CI job already runs (`crop_data_matrix` and the preset steps). New device rows go into those files. `ci.yml` does not change; if a row cannot run without a `ci.yml` change, stop and ask the Product Owner.
- **Four pushes only: P1 (G1, after T03), P2 (G2, after T12), P3 (G4, after T18), P4 (G-final, after T20).** Before each push, run `flutter analyze` and `flutter test` locally, and both must be green. Commits between pushes stay local.
- **API 28 flake rule** (from FEAT-018): a failed CI integration job may be re-run once. If it fails again, stop and report to the Product Owner.
- **Safety:** test images are synthetic only (generated gradients, noise, flat "signature-like" strokes on white, transparent PNGs, plus FEAT-004's synthetic set and the existing `crop_fixtures`). File names follow `exactsize-300x300-[TOKEN].jpg`; any form name is `[FORM_NAME]`, any sensitive value `[PLACEHOLDER]`. Never log, print or commit a JPEG quality number, closest or probe size, KB value, dimension, path or name. Tools print row IDs, enum codes, PASS/FAIL and hashes only; measured numbers go into the Test record, never into logs. No real photo, signature or card goes anywhere.

## Decision gates
| Gate | Task | Passes when | If it fails / what it blocks |
|---|---|---|---|
| G0 PRD re-approvals | T01 → Product Owner | The Product Owner types `/approve FEAT-004` and `/approve FEAT-006` for the versions that carry FEAT-015's change requests, and answers the FEAT-002, FEAT-007 and FEAT-008 notes (T01). After T20, the Product Owner types `/approve FEAT-004 implemented` and `/approve FEAT-006 implemented` to restore `Implemented` | **`/approve FEAT-004` blocks T04 and every later code task.** `/approve FEAT-006` blocks T13 and T15 to T17. The FEAT-002 note answer ("no FEAT-002 change needed" or a FEAT-002 `/approve`) blocks T02 |
| G-D Determinism | T02 | Two renders of the same crop session give byte-identical buffers (host and API 36.1, then API 28 at P1) | **Stop and report.** The tech section 11 alternative (keep the buffer for the switched run) changes ADR-003 ownership, so the architect proposes an ADR and the Product Owner decides. Blocks T06 and later |
| G-C `closestBytes` at floor | T03 | The test shows `closestBytes` for `TOO_DEGRADED` is the size at `qFloor` | Not a stop: PRD OQ-7 already decided. T13 then omits the size sentence for `TOO_DEGRADED`, and the result goes into the Test record |
| G1 Spikes on device | T03 | Local `flutter analyze` and `flutter test` green. Then push **P1**: CI green, and the API 28 determinism row passes | Blocks T04 |
| G2 Data layer | T12 | Runner, service, controller, log, engine, corpus, `qWarn` and timing tasks green locally; API 36.1 corpus and timing rows pass. Then push **P2**: CI API 28 green, including the truth corpus and floor rows | Blocks T13 |
| G3 Design | T14 | The Product Owner accepts `design.md`, including final English wording | **Blocks T15, T16, T17 and every failure-screen UI change** |
| G4 UI and strings | T18 | UI, flow, a11y and six-locale tests green locally. Then push **P3**: CI green | Blocks T19 |
| G-final | T20 | The Product Owner accepts the six key-state screenshots, the offline rows pass, local `flutter analyze` and `flutter test` are green. Then push **P4**: CI green | T20 stays unticked. G0's `implemented` re-approvals wait for it |
| G-Fill FEAT-008 shipped | T21 | FEAT-008 is `Implemented` and its failure path carries `Notice.bordersAdded` (note in T01) | T21 stays unticked; see "Sign-off with T21 open" |

## Tasks

### - [x] FEAT-015-T01 — PRD change requests for FEAT-004 and FEAT-006 (docs only); notes to FEAT-002, FEAT-007, FEAT-008
- **Implements:** FR-1, FR-3, FR-5, FR-7, FR-16, FR-20 (enablers), tech section 10 · **ADRs:** —
- **Depends on:** —
- **Size:** XS (≈ 0.05 d)
- **Scope:** apply the change requests in tech section 10. Each file gets `updated: 2026-12-01`, status `Under Discussion`, and one Change log line that cites FEAT-015-TECH section 10.
  - `docs/features/FEAT-004-*/prd.md` → v1.4: items (a) to (f): probe moves to a cancellable phase 2 using full `planJpeg` with `jpegWouldFit` as the gate; probe for `PNG_BELOW_MIN`; `Notice.qualityLowered`, `Notice.formatChanged`, `CompressionRequest.formatSwitched`; the early-failure callback; the distinct `TOO_DEGRADED` message with the size sentence left out when `closestBytes` is null; the `OutcomeLog` suggestion line and the `qualityLowered` filter.
  - `docs/features/FEAT-006-*/prd.md` → next minor: FR-20 "failure state unchanged" becomes "failure state gains the FEAT-015 area"; the two new notices show in the notice area; the Format row uses the run's spec.
  - **Shared bump with FEAT-008-T01.** FEAT-008-T01 also bumps the FEAT-004 and FEAT-006 PRDs and has not run yet. Before editing, read each PRD's frontmatter and Change log:
    - if FEAT-008-T01 has already bumped it and that version is still `Under Discussion` (not re-approved), add FEAT-015's items to **that pending version** with a second Change log line under the same version number. Do not bump twice;
    - if FEAT-008's bump was already re-approved, bump again (next minor);
    - if FEAT-008-T01 has not run, bump as above. The orchestrator applies the same rule when FEAT-008-T01 runs later.
  - **Notes, not edits** (told to the Product Owner in chat; this task does not touch these docs): **FEAT-008**: add `bordersAdded` to failures as well as successes, and make `CropController.setMode` callable on return (needed by T21). **FEAT-002**: re-render the current crop on request (T02 lifts the render call into `CropController`, behaviour-neutral; AC-8.3 already promises identical output). **FEAT-007**: its failure branch changes, and its suite is the regression gate. For each note the Product Owner says whether a PRD change is wanted.
  - Committed locally and pushed with P1.
- **Done when:** `git diff` shows only the FEAT-004 and FEAT-006 PRD files, each with a Change log line, status `Under Discussion`, and either one new version or FEAT-015 lines added to FEAT-008's pending version (never two bumps). No FEAT-002, FEAT-007 or FEAT-008 doc, code, roadmap or ADR changed. The Product Owner is told that G0 is needed, which tasks each `/approve` blocks, and the three notes.

### - [x] FEAT-015-T02 — Spike: re-render the current crop, determinism test (NFR-3) — gate G-D
- **Implements:** NFR-3 (precondition), FR-6 (re-render path), tech risks 1 and 2 · **ADRs:** ADR-001, ADR-003
- **Depends on:** T01 (FEAT-002 note answered)
- **Size:** M (0.5 d, time-boxed spike)
- **Scope:**
  - Lift the render call into `CropController` (`cropRect` and `upscaleFactor` are already getters there) so `_CropStep` can ask for the current crop again. No behaviour change on the existing Continue path.
  - New host test `render_determinism_test.dart`: render the same synthetic session twice through the lifted call and compare buffer SHA-256. Cover JPEG and PNG sources, an EXIF-rotated fixture, a transparent PNG and an upscaled crop.
  - New row in `integration_test/crop_data_matrix.dart`: `determinism:<row>` renders twice on device and asserts equal SHA. It prints row ID and PASS/FAIL only.
- **Done when:**
  - The host test and the API 36.1 row pass with equal SHAs for every case.
  - A planted one-byte change in the second buffer makes both fail.
  - The existing FEAT-002 crop tests and goldens pass unchanged.
  - The result is in the Test record. If any pair differs, G-D fails: stop and report.

### - [x] FEAT-015-T03 — Spike: `closestBytes` at the floor for `TOO_DEGRADED` (OQ-7) — gate G-C, push P1
- **Implements:** FR-3, AC-1.1, AC-1.5 (input) · **ADRs:** ADR-002
- **Depends on:** T02 (G-D)
- **Size:** XS (0.1 d)
- **Scope:** add a unit test next to FEAT-004's `size_search` tests. For synthetic detailed images whose window needs quality below `qFloor`, assert that `CompressionFailure.closestBytes` for `TOO_DEGRADED` equals the byte length of the encode at `qFloor` (same config and metadata). No `lib/` change. Then run G1 and push **P1**.
- **Done when:**
  - The test passes (G-C holds), or it shows a mismatch, which is recorded and makes T13 omit the `TOO_DEGRADED` size sentence (the test then asserts the mismatch so the choice stays visible).
  - Local `flutter analyze` and `flutter test` are green.
  - P1 CI is green, and the API 28 `determinism:` rows pass (one re-run rule).
  - Both results are in the Test record.

### - [x] FEAT-015-T04 — Domain types, constants and `qualityLowered()`
- **Implements:** FR-5 (`JpegProbe`), FR-7 (`formatSwitched`), FR-16 (pure rule), FR-17 (band starts at floor), NFR-9 · **ADRs:** —
- **Depends on:** T03 (G1), G0 (`/approve FEAT-004`)
- **Size:** S (0.25 d)
- **Scope:** `compression_result.dart`: `Notice.qualityLowered`, `Notice.formatChanged`, `enum JpegProbe`, `CompressionFailure.probe` and `.probeFlattened`. `compression_request.dart`: `formatSwitched` and the `probe: bool` flag (tech section 4, item 1). New `suggestions.dart` with `qWarn`, `probeTimeBox`, `maxSwitches`, `maxItems` and `qualityLowered()`. Every test fake that builds these types is updated in the same PR.
- **Done when:** unit tests pass for:
  - `qFloor < qWarn <= 100` (NFR-9), and a planted `qWarn = qFloor` fails it;
  - `qualityLowered` true only for JPEG, `paddingBytes == 0`, quality in `[qFloor, qWarn)`; false for PNG, padded files, quality 100, null and `qWarn` itself (AC-6.1 to AC-6.3);
  - `toString()` of `CompressionFailure` and `CompressionRequest` holds no quality or size digits.

  Existing FEAT-004 tests pass unchanged.

### - [x] FEAT-015-T05 — Pure suggestion engine `suggest()` with table tests
- **Implements:** FR-1, FR-4, FR-6 (offer rule), FR-8, FR-9, FR-10 (branch only, input `false`), FR-11, FR-14, FR-15 (`noneLeft`, `maxSwitches`), FR-25 (no Won't kinds), NFR-8 · **ADRs:** —
- **Depends on:** T04
- **Size:** M (0.5 d)
- **Scope:** `suggest(SuggestionInput)` in `suggestions.dart`, following the PRD section 5 catalog. `fitWithBorders` is hard-wired `false` at the call site until T21. New `suggestions_test.dart`.
- **Done when:** the table test covers every reason (6 size reasons plus one non-size reason) × target format × `fitWithBorders` × probe value × `probeFlattened` × tried list × switches, and asserts:
  - items follow catalog order, never more than `maxItems`;
  - JPEG item only for a PNG target with `fits` or `fitsLowQuality`, never when `(jpeg, mode)` is tried; caveat flags for transparency (FR-8) and lower quality (FR-9) carry no number;
  - Fill only for `PNG_BELOW_MIN`/`BELOW_MIN` with Fit and borders, never when tried; no Fit, no PNG, no computed size kind exists (FR-11, FR-25);
  - photo tip only for `TOO_DEGRADED`, `ABOVE_MAX`, `PNG_ABOVE_MAX`;
  - `noneLeft` true exactly when a switch was tried and no conditional item remains; `switches == maxSwitches` offers no switch;
  - non-size reasons give an empty set (FR-1).

### - [x] FEAT-015-T06 — Runner phase 2: probe, time box, cancel, progress mute, buffer release
- **Implements:** FR-5, FR-19, FR-20 (bytes dropped, buffer freed), NFR-1 (early failure), NFR-2 (no second buffer) · **ADRs:** ADR-001, ADR-002, ADR-003
- **Depends on:** T05, G-D
- **Size:** L (0.75 d)
- **Scope:** `compression_runner.dart` / `_workerMain` and `_BoundEncoder`; `png_plan.dart` drops the inline probe and keeps `jpegWouldFit` as the gate (tech sections 3 and 4, contract items 1 to 5). The `png_plan` tests that asserted the inline probe change on purpose, and the PR says so.
- **Done when:** runner tests (using the `wrapEncoder` hook with slow and OOM encoders) pass for:
  - phase 1 sends `_Early(failure)` before any phase-2 encode;
  - `PNG_ABOVE_MAX` with `jpegWouldFit == false` gives `noFit` with zero phase-2 passes;
  - `probe: false` (switched or tried) runs no phase 2;
  - **time box:** a slow encoder gives `skipped` within `probeTimeBox` plus 1 s, with the phase-1 failure intact;
  - **cancel:** cancel during phase 2 gives `skipped`, the worker exits, and no failure is reported as a run failure;
  - OOM encoder gives `skipped`, no crash;
  - no progress event after phase 1 (a `Done` is never overwritten by `Running`);
  - **leak test:** after finish, cancel and time-out the native buffer is freed exactly once and no file exists under the app cache (AC-9.3);
  - at most 10 phase-2 encode passes.

  FEAT-004's other suites pass unchanged.

### - [x] FEAT-015-T07 — Service notices and `CompressionController` (early failure, `probing`, cancel-and-await)
- **Implements:** FR-2 (early), FR-7 (notice), FR-16 (notice), FR-19 (one probe at a time), NFR-1 · **ADRs:** ADR-001, ADR-003
- **Depends on:** T06
- **Size:** M (0.5 d)
- **Scope:** `compression_service.dart` passes `onFailureEarly` and adds `qualityLowered` and `formatChanged` on success. `compression_providers.dart`: `CompressionDone.probing` and `.formatSwitched`; `start()` cancels and awaits any in-flight probe; `cancel()` stops a probe.
- **Done when:** service and controller tests pass for:
  - state goes `Running` → `Done(probing: true)` → `Done(probing: false, probe: …)`, and the message source does not change between the two `Done` states (AC-1.4);
  - `start()` during a probe leaves one worker and one live buffer (counter), not two;
  - a soft-band JPEG success carries `qualityLowered`; quality ≥ `qWarn`, PNG and padded files do not;
  - a `formatSwitched` success carries `formatChanged`; an unswitched run does not;
  - the success path logs once, at the final result, as today.

### - [x] FEAT-015-T08 — `OutcomeLog` suggestion line, `qualityLowered` filter, log-sink test
- **Implements:** FR-20, NFR-7, AC-9.1, OQ-T1 · **ADRs:** —
- **Depends on:** T07
- **Size:** S (0.2 d)
- **Scope:** `outcome_log.dart`: `suggestion(SuggestionCode)` writes `exactsize.suggestion code=SUG_…` (codes from PRD section 5 plus `PROBE_SKIPPED`); `qualityLowered` is filtered from `notices=` (like FEAT-008's `bordersAdded`). New log-sink test capturing every sink (`debugPrint`, `developer.log`, the wrapper, `FlutterError.onError`) across: `TOO_DEGRADED`, `ABOVE_MAX`, `PNG_ABOVE_MAX` with fit and no-fit, `PNG_BELOW_MIN`, `NO_FIT`, switched success, soft-band success, probe skipped.
- **Done when:**
  - Every captured line matches the enum-only pattern; no line holds a digit outside the fixed prefix; `qualityLowered` never appears.
  - A planted log of the quality number, a KB value or a path makes the test fail.
  - No log or crash path passes failure, probe or suggestion data to any SDK (grep of the ad and analytics call sites finds none).

### - [x] FEAT-015-T09 — `SuggestionController`, `TargetSpec.request`/`withFormat`, double-tap guard
- **Implements:** FR-15, FR-24, FR-7 (typed spec untouched), AC-7.3, AC-7.4, AC-9.4 · **ADRs:** ADR-001
- **Depends on:** T05
- **Size:** M (0.5 d)
- **Scope:** new `suggestion_controller.dart` (memory-only tried set, `switches`, `switching`, `markTried`, `clear()`; tech section 5 lifetimes). Additive `TargetSpec.request(px, {format, formatSwitched})` and `withFormat()`.
- **Done when:** unit tests pass for:
  - `clear()` on edit target, choose another, start over, target-route pop and crop `end()`; kept on Back to crop and Try Fill (OQ-T4);
  - a 4-tap sequence with fake results never repeats a (format, mode) pair for the same photo and spec, and stops at 2 switches (AC-7.3);
  - **double-tap guard:** a second switch call while `switching` is a no-op (one `start()` recorded);
  - `withFormat(jpeg)` returns a copy; the typed spec still reads PNG (AC-2.4);
  - no `shared_preferences`, file write or log call in the controller (grep).

### - [x] FEAT-015-T10 — Probe truth corpus and no-export-below-floor test
- **Implements:** NFR-3, AC-2.7, FR-17, AC-6.4, FR-5, OQ-T3 · **ADRs:** ADR-002, ADR-003
- **Depends on:** T02, T07, T09
- **Size:** M (0.4 d)
- **Scope:**
  - Host test `probe_truth_corpus_test.dart` over FEAT-004's synthetic set plus flat signature PNGs, transparent PNGs and detailed noise, at PNG targets that hit `PNG_ABOVE_MAX` and `PNG_BELOW_MIN`. For each case: run the PNG job (probe), then re-render (T02 path) and run the switched JPEG job.
  - Same rows on device in `crop_data_matrix` (`truth:<row>`).
  - **Floor assertion:** every exported JPEG in the corpus, including every switched run and every 2-step chain, has quality ≥ `qFloor`.
  - Count `jpegWouldFit` gate misses (gate says no, full probe would fit) for OQ-T3.
- **Done when:**
  - Probe `fits`/`fitsLowQuality` ⇒ switched run success in 100% of rows, host and API 36.1 (NFR-3).
  - Zero exported JPEGs below `qFloor` (FR-17).
  - A planted floor change (`qFloor - 1`) fails the floor assertion.
  - The gate miss rate is recorded in the Test record (number only, no image data).

### - [x] FEAT-015-T11 — `qWarn` tuning on FEAT-004's synthetic set
- **Implements:** FR-16, OQ-3, NFR-9 · **ADRs:** ADR-002
- **Depends on:** T10
- **Size:** S (0.3 d)
- **Scope:** a host tuning test that encodes the synthetic set (photos and signature strokes) at qualities from `qFloor` to 100 and reports, per quality, the share of cases with visible-artefact markers (the same SSIM or edge metric FEAT-004 used to pick the floor). Keep `qWarn = 60` unless the data show a clearly better value in `(qFloor, 100]`; any change is one constant edit. If signature strokes break up above `qWarn`, record it for PRD OQ-4 (no per-kind floor here).
- **Done when:**
  - The tuning table is in the Test record (quality and share only).
  - The chosen `qWarn` passes the T04 NFR-9 test and T07's notice tests.
  - Any change from 60 is noted in the Test record and in the P2 report to the Product Owner.

### - [x] FEAT-015-T12 — Probe timing, `probeTimeBox` tuning, memory at 2 MP and 24 MP — gate G2, push P2
- **Implements:** NFR-1, NFR-2, FR-19, NFR-10, OQ-T2 · **ADRs:** ADR-003
- **Depends on:** T11
- **Size:** S (0.3 d)
- **Scope:** `crop_data_matrix` rows `probe-time:2mp` and `probe-mem:2mp`, `probe-mem:24mp` with synthetic sources generated at runtime (not committed). Record median and p95 probe time and peak PSS (`dumpsys meminfo`) on API 36.1 locally, and on API 28 in CI at P2. Tune `probeTimeBox` (one constant) only if the 2 GB data say so. Then run G2 and push **P2**.
- **Done when:**
  - Each row ends in a probe result or `skipped`, never a crash or ANR; the 24 MP row may be `skipped` (FR-19).
  - Median and p95 at 2 MP and peak PSS above FEAT-004's baseline are recorded against ≤ 3 s / ≤ 8 s and 60 MB (best effort, information only).
  - Local `flutter analyze` and `flutter test` are green.
  - P2 CI API 28 is green, including the `truth:`, floor and `probe-` rows (one re-run rule).

### - [x] FEAT-015-T13 — English ARB keys, `OutcomeMessages`, banned-phrase test
- **Implements:** FR-3, FR-13, FR-14 (text), FR-18, FR-23 (English), FR-7 and FR-16 (notice text), FR-8, FR-9 (caveats), AC-1.2, AC-1.5, AC-5.4, AC-6.5 · **ADRs:** —
- **Depends on:** T12 (G2), T03 (G-C result), G0 (`/approve FEAT-006`)
- **Size:** S (0.3 d)
- **Scope:**
  - About 14 keys in `lib/l10n/app_en.arb` from PRD section 8 drafts, each with an `@` description and ICU placeholders; numbers and units go through `_iso`; no concatenation. Run `flutter gen-l10n`.
  - `outcome_messages.dart`: honest `TOO_DEGRADED` text distinct from `ABOVE_MAX`; size sentence omitted when `closestBytes` is null (fixes the `?? 0` bug) and for `TOO_DEGRADED` if G-C failed; `NO_FIT` narrow-range text; direction line with FEAT-006 rounding; notice texts; item labels and semantics labels with caveats.
  - Banned-phrase test over every FEAT-015 key: stems "accept", "approve", "pass", "valid", "guarantee", "safe to upload", plus the FEAT-008 list ("compliant", "certified", "official"). The allowed condition "only if your form accepts JPEG" is whitelisted by exact key.
  - **English only.** The six-locale presence check stays red locally until T18. Push nothing.
- **Done when:**
  - Message tests pass: `TOO_DEGRADED` ≠ `ABOVE_MAX`; null `closestBytes` prints no "0 KB"; rounding matches FEAT-006 FR-6.
  - The banned-phrase test passes, and a planted "will be accepted" fails it.
  - The new notices show through FEAT-006's notice loop in an existing result-screen widget test, before Save and Share, with no number.
  - The only expected failure is the six-locale presence check.

### - [x] FEAT-015-T14 — Design gate: tell the Product Owner, then one impeccable lean pass
- **Implements:** FR-2, FR-21, NFR-4 (inputs), tech section 10 design gate · **ADRs:** —
- **Depends on:** T13. The Product Owner is told first, in chat, before any design work starts
- **Size:** S (0.25 d)
- **Scope:** one short impeccable pass in lean mode on Material 3: no image comps, no reviewer subagents, one round (CLAUDE.md, Budget). Output `docs/features/FEAT-015-quality-guard-suggestions/design.md`, frontmatter `id: FEAT-015-DESIGN`, status `Proposed`. It covers: message, "Checking options" (reduced-motion variant), items and fixed actions order; button form and caveat lines; none-left state; `TOO_DEGRADED` state; notice order on the result screen; 200% font and RTL reflow; 48 dp targets and no colour-only status; final English wording (diffs from T13 listed); the six key states for T20. No code change.
- **Done when:** `design.md` exists with every item above, its strings stay within the T13 key list and pass the banned-phrase stems, and the Product Owner accepts it (G3), recorded in the Test record.

### - [x] FEAT-015-T15 — `FailureSuggestions` widget
- **Implements:** FR-1, FR-2, FR-12 (always present), FR-14 (Choose another photo), FR-21, NFR-4, AC-1.3, AC-1.4, AC-7.1, AC-8.1, AC-8.2, AC-8.5 · **ADRs:** ADR-001
- **Depends on:** T14 (G3)
- **Size:** L (0.75 d)
- **Scope:** new `failure_suggestions.dart` per `design.md`; apply any accepted wording change to `app_en.arb` first. Hosted in the `result_screen.dart` failure branch for the six size reasons only.
- **Done when:** widget tests pass for:
  - one test per reason; non-size reasons render today's branch unchanged (FR-1);
  - Edit target, Choose another photo and Back enabled on the first frame and while `probing` (AC-7.1);
  - message position unchanged when items arrive (AC-1.4); no "Matches", success or Save state (AC-1.3);
  - one polite `SemanticsService.announce` when `probing` turns false, no focus move; accessible names include the caveat (AC-8.2);
  - **probe skipped/time-out:** no items, message and fixed actions stay;
  - `androidTapTargetGuideline` and text-contrast guideline pass; reduced motion shows a static "Checking options";
  - 360×640 at 200% in en, ar and hi: nothing clipped, no horizontal scroll, mirrored in RTL.

### - [x] FEAT-015-T16 — Switch and edit flow: `_CropStep` callbacks, run spec on the result screen
- **Implements:** FR-6, FR-7, FR-12, FR-15 (clear paths), FR-24, AC-2.2, AC-2.4, AC-2.5, AC-3.2, AC-5.1, AC-7.2 · **ADRs:** ADR-001, ADR-003
- **Depends on:** T15
- **Size:** L (0.75 d)
- **Scope:** `app_flow.dart` `_CropStep`: `onSwitchToJpeg` (set `switching`, `markTried`, re-render via T02, `start(spec.request(px, format: jpeg, formatSwitched: true))`), `onEditTarget` (pop to target route, `clear()`); Choose another photo and start over call `clear()`. `result_screen.dart` uses `spec.withFormat(jpeg)` for FEAT-006 rows when `formatSwitched`.
- **Done when:** flow tests with synthetic images pass for:
  - PNG too big → tap JPEG → JPEG in window, format-change notice, FEAT-006 Format row compares to JPEG (AC-2.2);
  - signature PNG too small → switch → padding notice and format-change notice (AC-3.2);
  - next photo: target step still shows PNG (AC-2.4);
  - Cancel during the switched run → crop step, original PNG target (AC-2.5);
  - switched run fails → no JPEG item; none-left text when nothing remains (AC-7.2);
  - Edit target keeps typed values and photo, no prefilled value (AC-5.1, FR-12);
  - no product control writes a KB or W×H value (grep and widget check, AC-5.2).

### - [x] FEAT-015-T17 — Robustness: rotation and locale, double-tap, operator handover, FEAT-007 regression
- **Implements:** FR-22, FR-24, FR-15, AC-7.3, AC-7.5, AC-9.4, NFR-4, NFR-8 · **ADRs:** ADR-001
- **Depends on:** T16
- **Size:** L (0.75 d)
- **Scope:** widget and flow tests only, plus fixes they reveal inside FEAT-015 files.
- **Done when:**
  - **State on rotation (FR-22):** rotation, font scale 1.0 → 2.0 and locale en → ar keep items, tried list and notices; the runner call counter stays 1 (no new probe or run).
  - **Double-tap guard:** two taps on "Make a JPEG instead" within one frame start one run (counter = 1) (AC-7.5).
  - A 4-tap flow sequence never runs a (format, mode) pair twice (AC-7.3).
  - **Operator handover:** two synthetic photos one after the other; the second failure screen shows nothing from the first (AC-9.4).
  - **FEAT-007 regression suite** passes unchanged, plus FEAT-004 and FEAT-006 suites, except tests changed on purpose (listed in the PR).

### - [x] FEAT-015-T18 — Translate the keys (es, pt, hi, id, ar) with a second blind review — gate G4, push P3
- **Implements:** FR-23, FR-18 (translations), NFR-6, AC-8.4 · **ADRs:** —
- **Depends on:** T17
- **Size:** M (0.5 d; the Product Owner's run time comes on top)
- **Scope:** hand-off. The Product Owner types `/l10n-translate <lang>` for es (es-419), pt (pt-BR), hi, id and ar (MSA, Western digits 0-9), one language at a time, vendored `localize-*` skills only. Only app strings go to the model.
  - These are high-risk failure, quality and format messages, so each language gets **the standard blind back-translation review plus a second blind review** by another fresh subagent, limited to the FEAT-015 keys. Both briefs ask: does any text imply a form will accept the file; does `TOO_DEGRADED` say the app chose not to make it; are caveats ("only if your form…", "may help") kept; are numbers, "KB", "PNG", "JPEG" LTR and unbroken. CLAUDE.md allows one reviewer per language; the second reviewer needs the Product Owner's go-ahead at G4 (Open item 3).
  - Status `AI-reviewed only`. One commit with all six ARBs turns the T13 red green. Then run G4 and push **P3**.
- **Done when:**
  - All keys are in all six ARBs, placeholders and ICU identical to English; `untranslated_messages.json` lists none of them.
  - `docs/l10n/ai-review-log.md` has two review entries per language, marked `AI-reviewed only`.
  - Six-locale presence and banned-phrase tests pass; the ar 200% test from T15 passes with real strings.
  - P3 CI is green (one re-run rule).

### - [x] FEAT-015-T19 — Offline rows (FEAT-016), Won't review, dependency diff
- **Implements:** NFR-5, AC-9.2, FR-25, NFR-10 · **ADRs:** —
- **Depends on:** T18 (G4)
- **Size:** S (0.15 d)
- **Scope:**
  - Add the FEAT-016 airplane-mode matrix rows "PNG too big → JPEG switch" and "signature PNG too small".
  - Won't review: grep shows no export-anyway, floor control, per-kind floor, Fill → Fit, computed W×H or KB value, mode probe or help link.
  - `git diff --stat <commit before T02> -- pubspec.yaml pubspec.lock android/**/build.gradle* android/app/src/main/AndroidManifest.xml` is empty.
- **Done when:** both airplane rows pass on API 36.1 with no network wait; the Won't grep finds nothing; the diff is empty; all are in the Test record.

### - [x] FEAT-015-T20 — G-final: key-state screenshots, closing checks — push P4
- **Implements:** NFR-4, NFR-6, FR-2, FR-3, FR-7, FR-16, FR-21 (visual) · **ADRs:** —
- **Depends on:** T19
- **Size:** S (0.25 d)
- **Scope:**
  - One emulator screenshot per key state on a debug build in English with synthetic images: **probing** ("Checking options"), **items** (JPEG switch and tip), **none-left**, **`TOO_DEGRADED`**, **quality notice** (soft-band success), **format-change notice** (switched success). For probing, use a large synthetic target; if the probe ends too fast, use the T06 slow-encoder hook in a debug-only integration harness, never in release code.
  - Save under `build/feat015_gfinal/`, do not commit; delete the synthetic images from the device afterwards.
  - Local `flutter analyze` and `flutter test`, then push **P4**. One `docs/CHANGELOG.md` line per task.
  - Tell the Product Owner that `/approve FEAT-004 implemented` and `/approve FEAT-006 implemented` can be typed, and how T21 is handled (below).
- **Done when:** the six screenshots show each state with nothing clipped and the Product Owner accepts them; P4 CI is green (one re-run rule); the Test record is complete; the Product Owner accepts the Open items.

### - [x] FEAT-015-T21 — Fill suggestion wiring (FR-10)
- **Deferred:** blocked on FEAT-008 Implemented (Product Owner 2026-12-04, G-final). Runs as a normal task once FEAT-008 is Implemented, without reopening FEAT-015 unless it reveals a PRD gap.
- **Implements:** FR-10, AC-4.1 to AC-4.4, FR-11 (flow) · **ADRs:** ADR-001
- **Depends on:** G-Fill: FEAT-008 `Implemented`, with `bordersAdded` on failures and `setMode` callable on return (T01 notes)
- **Size:** M (0.5 d)
- **Scope:** replace the hard-wired `false` with `failure.notices.contains(Notice.bordersAdded)`; `onTryFill` pops to crop, calls `setMode(fill)`, `markTried`, runs no compression; FEAT-008's confirmations still apply. Run the "Try Fill" English and translated strings through T13 and T18's checks if they are new.
- **Done when:** flow tests pass: Fit with borders + `BELOW_MIN`/`PNG_BELOW_MIN` shows "Try Fill" with "may help" and the crop line (AC-4.1); tap → crop step, Fill selected, crop restored, runner counter 0 until Continue (AC-4.2); no item for Fill, Fit without borders or the too-big reasons (AC-4.3); PNG → JPEG → Fill chain stops at 2 switches; log-sink test still passes.

**Sign-off with T21 open (proposal, Product Owner decides at G-final).** FR-10 is a Should and depends on a later milestone. Proposed: `/approve FEAT-015 implemented` may be typed with T21 unticked. T21 stays in this file as a **deferred row** marked "Deferred: blocked on FEAT-008 Implemented", and the orchestrator records the deferral in `docs/product/decisions.md`. When FEAT-008 reaches `Implemented`, T21 runs as a normal task (CHANGELOG line, tick, one push) without reopening FEAT-015's status, unless it reveals a PRD gap. Alternative: move T21 into FEAT-008's task list as a follow-up; that needs a FEAT-008 tasks change, which this task list does not make.

## Effort reconciliation
| Tech Effort line | Tech days | Tasks | Task days |
|---|---|---|---|
| Runner phase 2, cancel/time-box, gate | 1.5 | T04 0.25, T06 0.75, T07 0.5 | 1.5 |
| Messages and notices | 0.5 | T08 0.2, T13 0.3 | 0.5 |
| Engine, tried list and tests | 1.0 | T05 0.5, T09 0.5 | 1.0 |
| Re-render and switch flow, incl. spike | 1.25 | T02 0.5, T16 0.75 | 1.25 |
| Failure screen with design pass, a11y, FEAT-007 regression | 2.0 | T14 0.25, T15 0.75, T17 0.75, T20 0.25 | 2.0 |
| Fill wiring (after FEAT-008) | 0.5 | T21 0.5 | 0.5 |
| l10n | 0.75 | T18 0.5 (second review included), T13 keys counted above | 0.5 |
| `qWarn` tuning, timing and truth corpus | 1.0 | T10 0.4, T11 0.3, T12 0.3 | 1.0 |
| Not in tech | — | T01 0.05, T03 0.1, T19 0.15 | 0.3 |
| **Total** | **8.5 d ≈ 1.7 pw** | 21 tasks | **8.55 d ≈ 1.7 pw** |

Not counted: Product Owner review time, `/l10n-translate` and review run time, CI wall time. Tight tasks: T06 (phase 2 plus five failure modes), T16 (re-render flow plus six flow tests), T17. Cut order if effort grows (tech section 9): FR-16 (T11, notice part of T07/T13), FR-14, FR-9, FR-8.

## Traceability
| Requirement | Tasks | Notes |
|---|---|---|
| FR-1 | T01, T05, T15 | Widget test per reason |
| FR-2 | T07, T14, T15, T20 | Actions enabled while probing |
| FR-3 | T01, T03, T13, T20 | Size sentence per G-C |
| FR-4 | T05 | Table tests |
| FR-5 | T01, T04, T06, T10 | |
| FR-6 | T02, T05, T16 | |
| FR-7 | T04, T07, T09, T13, T16, T20 | Typed spec untouched |
| FR-8 | T05, T06, T13 | Should |
| FR-9 | T05, T13 | Should |
| FR-10 | T05 (inert branch), T21 | Should; deferred until FEAT-008 |
| FR-11 | T05, T21 | |
| FR-12 | T15, T16 | |
| FR-13 | T13 | |
| FR-14 | T05, T13, T15 | Should |
| FR-15 | T05, T09, T16, T17 | |
| FR-16 | T04, T07, T11, T13, T20 | Should; `qWarn` tuned in T11 |
| FR-17 | T04, T10 | Floor test includes switched runs and chains |
| FR-18 | T13, T14, T18 | Banned-phrase test plus two blind reviews |
| FR-19 | T06, T07, T12, T15 | Time box and cancel tests in T06 |
| FR-20 | T06, T08 | Log-sink test in T08 |
| FR-21 | T15, T20 | |
| FR-22 | T17 | |
| FR-23 | T13, T18 | |
| FR-24 | T09, T16, T17 | Double-tap guard |
| FR-25 | T05, T19 | Won't review |
| NFR-1 | T06, T07, T12 | Timing best effort |
| NFR-2 | T06, T12 | |
| NFR-3 | T02, T10 | Determinism plus truth corpus |
| NFR-4 | T14, T15, T17, T20 | |
| NFR-5 | T19 | FEAT-016 rows |
| NFR-6 | T18, T20 | `AI-reviewed only` |
| NFR-7 | T08 | Every task: synthetic data only |
| NFR-8 | T04, T05, T06, T17 | FEAT-004/006/007 suites |
| NFR-9 | T04, T11, T12 | |
| NFR-10 | T03, T12, T18, T20 | API 28 in CI at P1 to P4 |

**Untraced (no task covers it fully):**
- PRD section 3 "Value" goal (≥ 70% reach an in-range file within 2 actions) is closed-test interview only; no task measures it.
- AC-9.1 "crash reports": R1 has no crash SDK, so the log-sink test covers what can be checked.
- TalkBack speech is covered by semantics tests only; no manual TalkBack run is planned.
- NFR-1 and NFR-2 numbers are information only (best effort), not a gate.
- OQ-12 compliance review (Data safety, card-photo reading) is outside this task list.

## Open items
1. **Shared PRD bumps with FEAT-008.** T01 and FEAT-008-T01 both edit FEAT-004 and FEAT-006. Whichever runs second adds to the pending version; the orchestrator applies that rule to FEAT-008-T01 too, since its doc is not edited here.
2. **Code overlap with FEAT-008.** T02 lifts the render call into `CropController`, which FEAT-008-T07 also changes. If both are in flight, merge order is FEAT-015 first (R1 Phase B).
3. **Second blind review (T18).** Covered by the workflow: `/l10n-translate` step 5 requires a second blind review by a third model for high-risk keys (failure and privacy messages), as done in FEAT-018-T09. Reviews still run one at a time, one language at a time. No extra go-ahead needed.
4. **T13 to T18 local red.** The six-locale presence check stays red until T18. Nothing is pushed in between.
5. **G-D failure path.** If renders differ, the fallback changes ADR-003 ownership and needs a new ADR and a Product Owner decision; T06 onward wait.
6. **CI emulator RAM for API 28** is not confirmed to be 2 GB [Assumption]. T12 records it; if larger, API 28 memory and timing numbers are noted as not representative.
7. **API 28 flake rule:** one re-run per push, then stop and report.

## Test record
_Filled in by T02 to T21 with the date, the device or CI run, and the result. Use row IDs, enum codes, hashes and aggregate numbers only: no image content, per-image quality or size, log lines or personal data. Use `[PLACEHOLDER]` for anything sensitive._

| Date | Task | Check | Device / run | Result |
|---|---|---|---|---|
| 2026-12-01 | T02 | `CropSession.renderRequest` built twice equals the current crop (host, `crop_controller_test`) | host | PASS |
| 2026-12-01 | T02 | `FEAT-015 determinism:` rows (jpeg, jpeg_exif6, png_alpha, png_chart, upscaled) with planted one-byte check | API 36.1 emulator | Pending: emulator stuck offline after start; API 28 runs them in P1 CI |
| 2026-12-01 | T03 | G-C: `TOO_DEGRADED` `closestBytes` equals A@qFloor on 3 synthetic photos (real libjpeg-turbo) | host | PASS |
| 2026-12-01 | T03 | Local `flutter analyze`, `flutter test` (898 tests) | host | PASS |
| 2026-12-01 | T02/T03 | P1 CI: `FEAT-015 determinism:` jpeg, jpeg_exif6, png_alpha, png_chart, upscaled (gate G-D) | CI run 46683759485, API 28 | PASS |
| 2026-12-01 | P1 | CI build, analyze, test, tree shaking; API 28 job failed once in `pick_share_test` (warm shares, element lookup, unrelated), green on the one allowed re-run | CI run 46683759485 | PASS |
| 2026-12-01 | T04 | `JpegProbe`, `probe`/`probeFlattened`, `formatSwitched`/`probe` flag, `suggestions.dart` constants and `qualityLowered()`; NFR-9 band with planted failure; no digits in `toString()`; compression suite unchanged (80 tests) | host | PASS. Deviation: `Notice.qualityLowered` and `Notice.formatChanged` move to T13 with their strings, since `OutcomeMessages.notice` is an exhaustive switch and untranslated text must not ship |
| 2026-12-01 | T05 | `suggest()` table test: 6,300 combinations (7 reasons × format × fit/borders × 5 probe values × flattened × 5 tried lists × 3 switch counts), catalog examples, three kinds only | host | PASS |
| 2026-12-01 | T06 | `runner_probe_test`: early failure before the probe, no progress after it, `noFit` with zero probe passes, `PNG_BELOW_MIN` probe, `probeFlattened`, `probe: false`, time box (700 ms box, skipped in under box + 1 s), cancel gives skipped, OOM gives skipped, ≤ 10 probe passes, buffer freed once, no temp file; full suite 914 tests | host | PASS. `planPng` keeps its one-pass gate unchanged, so no FEAT-004 test changed |
| 2026-12-01 | T07 | Controller: `Running` → `Done(probing)` → `Done(probe)` with the same message; `start()` during a probe cancels and awaits it (one run at a time, max 1 live); `cancel()` during a probe gives skipped; `formatSwitched` carried. Service: soft-band JPEG success carries `qualityLowered`, quality ≥ `qWarn` and PNG do not; switched success carries `formatChanged`; log lines hold neither `qualityLowered` nor digits; full suite 919 tests | host | PASS. `Notice.qualityLowered`/`formatChanged` and their English strings landed here after all (English-first keys listed in `untranslated_messages.json` until T18), together with the `OutcomeLog` filter so no build logs the quality signal; this replaces the T04 deviation note |
| 2026-12-01 | T08 | `suggestion_log_sink_test`: wrapper, `debugPrint` and `FlutterError.onError` captured over ABOVE_MAX, TOO_DEGRADED, soft-band success, PNG_ABOVE_MAX fit and no-fit, PNG_BELOW_MIN, probe skipped (logs `PROBE_SKIPPED`), switched success, NO_FIT line, every `SuggestionCode`; all lines enum-only, no digit, no `qualityLowered`; planted quality, KB and path lines are caught; no ad, analytics, crash or `dart:developer` call site in `lib/`; full suite 922 tests | host | PASS |
| 2026-12-01 | T09 | `SuggestionController`: 4-tap chain with the engine never repeats a (format, mode) pair and stops at 2 switches; double tap starts once; `clear()` empties, no clear keeps; `withFormat` copy keeps the typed PNG; `request(format, formatSwitched, probe)`; no storage, file or log call; full suite 927 tests | host | PASS. The `clear()` call sites (edit target, choose another, start over, route pop, crop end) are wired with the flow in T16 |
| 2026-12-01 | T10 | Probe truth corpus (26 synthetic rows: photos, noise, transparent photos, signatures, transparent signatures, tiny photos; PNG_ABOVE_MAX and PNG_BELOW_MIN): probe fits ⇒ switched run success 19/19; 19 exported JPEGs, 0 below `qFloor`; planted `qFloor - 1` caught; `jpegWouldFit` gate said no 5 times, misses 0 | host | PASS |
| 2026-12-01 | T10 | `truth:` rows in `crop_data_matrix` | API 36.1 emulator | Pending (emulator offline); API 28 at P2 CI |
| 2026-12-01 | T11 | `tool/qwarn_study.dart` on the FEAT-004-T26 set (4 photos, 4 signatures), marker = luma SSIM < 0.95 or more stroke parts than the original. Share marked, photo / signature: q40 50% / 100%; q45 to q55 50% / 50%; q60 to q90 50% / 0%; q95 and q100 0% / 0%. The two noisy photos stay under 0.95 SSIM up to q90 because of their own noise, so the photo column does not discriminate; signature strokes stop breaking at q60 | host | `qWarn` stays 60 (T04 NFR-9 and T07 notice tests pass). For PRD OQ-4: signature strokes break up at q55 and below, above the floor of 40; no per-kind floor in R1 |
| 2026-12-01 | T13 | 18 English keys (plus the 2 notice keys from T07) with descriptions; banned-phrase test over the 20 FEAT-015 keys with a planted "will be accepted" caught and only `suggestJpegCaveat` allowed "accept"; `TOO_DEGRADED` ≠ `ABOVE_MAX`; null `closestBytes` never shows "0 KB"; FEAT-006 rounding (50.1 KB up, 19.5 KB down); NO_FIT narrow text; item caveats without numbers; the two notices show through `SpecCheckView` with no digit; full suite 935 tests | host | PASS. Other locales fall back to English and are listed in `untranslated_messages.json` until T18, so the presence test stays green |
| 2026-12-01 | T02, T10, T12 | `crop_data_matrix` (47 tests) on the connected phone, API 36, in place of the API 36.1 emulator (Product Owner 2026-12-01: emulator stopped, use the device): `FEAT-015 determinism:` jpeg, jpeg_exif6, png_alpha, png_chart, upscaled PASS; `truth:` 19/19, 19 exported, gate-no 5, misses 0; `probe-time:2mp` median 795 ms, p95 909 ms (target ≤ 3 s / ≤ 8 s); `probe-mem:2mp` peak RSS +33 MB (≤ 60 MB); `probe-mem:24mp` PNG_ABOVE_MAX, probe fits, peak RSS +244 MB (information only; no crash); FEAT-018 logcat scan 0 hits; test build removed after the run | physical phone, API 36 | PASS. `probeTimeBox` stays 8 s |
| 2026-12-01 | T12, P2 | CI run 46703483880 (first try): build, analyze, test, tree shaking green; API 28 job green with `FEAT-015 determinism:` 5/5 PASS, `truth:` 19/19, gate misses 0, `probe-time:2mp` median 322 ms, p95 351 ms, `probe-mem:2mp` peak RSS +155 MB, `probe-mem:24mp` PNG_ABOVE_MAX, probe fits, +259 MB, no crash | CI API 28 | PASS (gate G2). Memory is above the PRD's 60 MB [Assumption] on API 28 (+155 MB, process RSS includes the PNG phase); information only per T12, reported to the Product Owner |
| 2026-12-01 | T14, G3 | `design.md` (FEAT-015-DESIGN) accepted by the Product Owner as proposed: amber on the JPEG switch (Edit target amber only when no switch), tip as text, notice order format changed, quality lowered, then FEAT-004 notices | Product Owner | Accepted |
| 2026-12-02 | T15 | `FailureSuggestions` widget tests (17): each of the six size reasons shows the message first and enabled fixed actions, no success state; probing shows Checking options, items arrive without moving the message; one polite announcement "Things to try: 2."; button labels include caveats; amber on the JPEG switch, Edit target chrome (amber when no switch); tip is text; probe skipped gives no items; none-left notice; switching disables switch keys; reduced motion shows a still icon; tap-target and text-contrast guidelines; 360×640 at 200% in en, ar (RTL) and hi without overflow; full suite 952 tests | host | PASS. Hosted in the result screen only when the flow passes `onEditTarget` (T16 wires it); non-size failures keep today's branch (existing result-screen tests unchanged) |
| 2026-12-04 | T16 | Flow tests (synthetic images): PNG too big, tap JPEG: the crop is rendered again, one JPEG run with `formatSwitched` and no probe, the format-change notice, the FEAT-006 Format row reads "target JPEG, this file JPEG, Meets" (AC-2.2); signature PNG too small, switch: format change shows above padding (AC-3.2); the typed form keeps PNG (AC-2.4); Cancel during the switched run lands on crop and Continue runs PNG again (AC-2.5); a switched failure offers no JPEG and shows none-left (AC-7.2); Choose another clears the tried list; Edit target returns to the same target step with typed values and photo kept and the failure dropped (AC-5.1, FR-12); source check: no FEAT-015 file writes a target value (AC-5.2); fixed notice order list covers every notice; full suite 959 tests | host | PASS. Two fixes inside the flow: the result screen keeps the run spec once a switch ran (sticky, so a later mismatch still shows its rows), and the entered-spec check ignores a switched success, since without that guard it measured the JPEG against PNG and deleted it (the AC-2.2 test fails without the guard). A render error on the switch leaves the failure screen as it is (shortcut, noted in code) |
| 2026-12-04 | T17 | Flow tests: landscape, 200% font and en to ar on the failure screen keep 2 items and the tried list with one run (no new run or probe), and on the switched success keep the format-change notice and the export panel (FR-22); two taps on "Make a JPEG instead" in one frame start one switched run and one render (AC-7.5); JPEG, Back, Continue: the PNG failure no longer offers JPEG and only one switched run exists (AC-7.3); a cancelled JPEG run is not counted as tried (AC-2.5); operator handover: a new share on the failure screen, then target and crop: the next failure shows the JPEG key, no none-left text, switches 0 (AC-9.4); FEAT-004, FEAT-006 and FEAT-007 suites pass unchanged (only `spec_check_view_test` gained FEAT-015 order checks); full suite 963 tests | host | PASS. Two fixes in `_switchToJpeg` found by these tests: it now starts only from a failure state (the second tap of a double tap started a second run), and a finished switched run is recorded as tried (Back then Continue offered JPEG again) |
| 2026-12-04 | T18 | The 20 FEAT-015 keys in es (es-419), pt (pt-BR), hi, ar (MSA, Western digits) and id through `/l10n-translate`, each with two blind reviews (Claude Sonnet, then Claude Haiku; Product Owner 2026-12-04), logged in `docs/l10n/ai-review-log.md` as AI-reviewed only. Fixes after review: es 9, pt 7, hi 13, ar 13, id 7. Shared decision (Product Owner left it to Claude): the range message says "create a file of {range}" in all five languages, including the shipped `outcomeCantReachRange`; ar and id also say "down to {max} or less". Open lists empty. `untranslated_messages.json` is empty; six-locale presence, banned-phrase and the T15 ar 200% tests pass with real strings; full suite 963 tests, analyze clean. The T06 temp-folder test now compares loose files only (it failed under parallel load) | host | PASS (gate G4) |
| 2026-12-04 | P3 | CI run 47282713620: build, analyze, test, tree shaking green; API 28 job failed on the first try while installing the APK (adb killed at the 900 s limit, no test ran), green on the one allowed re-run: `truth:` 19/19, gate misses 0, `probe-time:2mp` median 339 ms, p95 353 ms, `probe-mem:2mp` +268 MB, `probe-mem:24mp` PNG_ABOVE_MAX probe fits +265 MB (memory information only, as at P2) | CI API 28 | PASS |
| 2026-12-04 | P3 (device) | Product Owner asked for the integration suite on the connected phone (Realme, API 36) after the API 28 install hang: bundle (64 tests, EXPECTED_SDK_INT=36), memory profile, decode matrix, crop data matrix (47 tests: FEAT-018 rows, `truth:` 19/19, gate misses 0, `probe-time:2mp` median 780 ms, p95 793 ms, `probe-mem:2mp` +33 MB, `probe-mem:24mp` PNG_ABOVE_MAX probe fits +242 MB), pick data matrix, target flow: PASS. pick_share_test failed once in "warm shares" and passed on the re-run (FEAT-018 logcat scan 0 hits), the same warm-share flake seen at P1. Not run on a personal phone: the offline run (turns the network off), the export bridge runs (write to the gallery and answer the permission dialog) and export reliability (fills storage, 20 kills); they ran green in P3 CI. Synthetic fixtures only; no ExactSize package left on the phone. The local API 36.1 emulator data was wiped at the Product Owner's request (overlays, quick-boot snapshot and stale locks removed; next start is a cold first boot) | physical phone, API 36 | PASS |
| 2026-12-04 | T19 | Airplane rows added to `integration_test/offline_test.dart` (FEAT-016 matrix): "PNG too big → JPEG switch" (640×480 synthetic photo, max 25 KB: PNG_ABOVE_MAX, probe fits, switched JPEG success with the format-change notice) and "signature PNG too small → JPEG switch" (400×150 synthetic signature, 80–100 KB: PNG_BELOW_MIN, probe fits, switched JPEG success with padding and format-change notices; the 20–50 KB window reached the minimum without padding, so the row uses 80–100 KB). Each row checks the device is offline first and finishes the failed PNG, its probe and the switched run within 8 s (no network wait). On the connected phone (Product Owner chose it over the API 36.1 emulator; Wi-Fi, mobile data and airplane mode set for the run and restored after): the whole offline file, 5 tests, PASS in 5 s; the two new rows took about 2 s and 1 s. Won't review: the FEAT-015 diff in `lib/` (since the commit before T02) has no export-anyway, floor control, per-kind floor, Fill → Fit, computed W×H or KB value, mode probe, help link or URL; the only hits are the comment and ARB descriptions that state those are absent. Dependency diff since the commit before T02 (01cb031^): `pubspec.yaml`, `pubspec.lock`, every Android `build.gradle*`, `settings.gradle.kts`, `gradle.properties`, `android/gradle/**` and `AndroidManifest.xml` unchanged (empty diff). Full suite 963 tests, analyze clean | physical phone, API 36; host | PASS |
| 2026-12-04 | T20 | Six key states on the connected phone (Realme, API 36; Product Owner chose the phone over the emulator), English, debug harness `integration_test/feat015_gfinal_demo.dart` with fixed run states and synthetic data (no picker, no gallery, no slow encoder needed: the probing state is held by the fake controller): probing (Checking options, Edit target amber), items (JPEG key amber with its caveat, tip as text, Edit target chrome with the size line), none-left (notice, Edit target amber, larger-size line), TOO_DEGRADED (own message with the smallest size, tip, Edit target amber), quality notice and format-change notice (scrolled: the Format row reads target JPEG, this file JPEG; the notice sits after the rows and before Save and Share). Nothing clipped at 1080×2340. Saved under `build/feat015_gfinal/` (not committed), status and navigation bars cropped off; the demo build was uninstalled. Analyze clean, full suite 963 tests | physical phone, API 36 | Accepted by the Product Owner 2026-12-04 (G-final), with the Open items and the T21 deferral |
| 2026-12-04 | P4 | CI run 47297220548 (first try): build, analyze, test, tree shaking and the API 28 integration job green, including the offline run with the two FEAT-015 airplane rows | CI API 28 | PASS (G-final complete) |
| 2026-12-04 | T21 | G-Fill met (FEAT-008 Implemented). `CompressionService` now adds `Notice.bordersAdded` to failures (final, early-probe and write-failed; not to cancelled), per decision 2026-12-01; the failure screen does not render notices and `OutcomeLog` still filters it. `ResultScreen.fit` comes from the crop session; `SuggestionInput.fit` and `fitWithBorders = failure.notices.contains(bordersAdded)` replace the hard-wired `false`; the tried marks use the real mode. `_tryFill` in `app_flow.dart`: one switch (`beginSwitch`), marks (run format, fit), pops to the crop route, `setMode(fill)` (the saved Fill crop comes back), runs no compression; FEAT-008's confirmations apply on Continue. Strings `suggestFill` and `suggestFillCaveat` already exist in all six locales (FEAT-008-T12), so there is no new l10n run. Tests: `app_flow_test.dart` +7: AC-4.1/4.2 (Fit with borders and BELOW_MIN shows "Try Fill" and "may help"; the tap gives the crop step, Fill, the earlier crop restored, one request until Continue, then a Fill render; no Fit suggestion afterwards); AC-4.3 for Fill, Fit without borders, ABOVE_MAX, PNG_ABOVE_MAX and TOO_DEGRADED; the PNG, JPEG, Fill chain stops at 2 switches ("We've tried the options"). The FEAT-008 log-sink test now expects the notice on a failure and still finds no leak in the log. Host suite 1072 pass, analyze clean | host | PASS |
| 2026-12-04 | T21 push | CI run 47372491286 (51303ab), first attempt: analyze, test, build, tree shaking and API 28 integration all green; share and export suites green; `fit-24mp` success (render 168 ms, peak RSS +283 MB, `fillRange` 55 ms) | CI API 28 | PASS |

## Instructions for Claude Code
- Before starting a task, read `prd.md`, `tech.md`, ADR-001, ADR-002 and ADR-003.
- Implement only the current task, in order. When done, tick its checkbox, commit, and add a line to `docs/CHANGELOG.md`. Push only at P1 (T03), P2 (T12), P3 (T18) and P4 (T20), after local `flutter analyze` and `flutter test`.
- Stop at every failing gate and report to the Product Owner. T02 waits for the FEAT-002 note answer; T04 waits for G0 (`/approve FEAT-004`) and G1; T06 waits for G-D; T13 waits for G2 and `/approve FEAT-006`; T15 to T17 wait for G3; T21 waits for G-Fill.
- Before T14, tell the Product Owner and start no failure-screen UI work.
- No new package, Gradle dependency, permission, network call, persisted state or counter. Never lower or bypass `qFloor`, and never loosen the banned-phrase lists or the log-sink test.
- Translations go only through `/l10n-translate <lang>`, typed by the Product Owner, with status `AI-reviewed only`. Never write "native-quality" or "native-reviewed".
- Never log or print a quality number, size, KB value, dimension, path or name. Use synthetic images and `[PLACEHOLDER]` values only.
- Never set a PRD, tech or tasks status to Approved, Rejected or Implemented.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve) |
