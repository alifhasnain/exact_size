---
id: FEAT-015-TECH
title: Over-compression guard and honest "can't reach this size" message — Technical Plan
status: Approved
version: 1.0
updated: 2026-12-01
links: [FEAT-015, FEAT-004, FEAT-006, FEAT-007, FEAT-008, FEAT-002, FEAT-005, ADR-001, ADR-002, ADR-003]
---

# FEAT-015 — Technical Plan

## 1. Summary
The JPEG probe runs **in the same worker isolate, on the same pixel buffer, right after the PNG encode fails**. The worker first sends the PNG failure early, so the message is drawn at once. It then runs FEAT-004's own `planJpeg` on that buffer as a second phase, under the same cancel flag plus a time box. The runner still frees the buffer in its `finally`, as ADR-003 requires. The buffer just lives until the probe ends.
A pure suggestion engine (domain) and an in-memory `SuggestionController` (Riverpod, presentation) choose at most 2 items and hold the tried list.
The JPEG switch re-renders the current crop and starts one run with `spec.request(pixels, format: jpeg, formatSwitched: true)`. The typed `TargetSpec` is never written.
The quality and format notices are two new `Notice` values added by `CompressionService`, so FEAT-006's existing notice loop shows them. The quality number never leaves one pure function.
The Fill suggestion is a branch of the engine whose input is hard-wired to `false` until FEAT-008 ships.
**No ADR**: every change stays inside FEAT-004/006/007 code and can be undone without migration.

## 2. Architecture impact
- **Changed (compression data):** `compression_runner.dart`. Adds a two-phase PNG job (failure first, then the probe), a phase flag that mutes progress during the probe, and the time box. `compression_service.dart` adds the two notices and the `onFailureEarly` pass-through. `outcome_log.dart` gets a `suggestion(SuggestionCode)` line and filters `qualityLowered`.
- **Changed (compression domain):** `compression_result.dart` gains `Notice.qualityLowered`, `Notice.formatChanged`, `enum JpegProbe` and `CompressionFailure.probe`, `.probeFlattened`. `png_plan.dart` no longer probes inline. It returns the PNG failure, and the runner runs the probe phase. `compression_request.dart` gains `formatSwitched`.
- **New (compression domain):** `suggestions.dart` holds the pure engine, `qualityLowered()` and the constants `qWarn`, `probeTimeBox`, `maxSwitches` and `maxItems` (NFR-9).
- **Changed (compression presentation):** `compression_providers.dart`. `CompressionDone` gains `probing` and `formatSwitched`. The controller handles the early failure and the final result, and `start()` cancels and awaits any in-flight probe. `outcome_messages.dart` gets the honest `TOO_DEGRADED` text, omits the size line when `closestBytes` is null, and adds the new notice and suggestion strings.
- **New (compression presentation):** `suggestion_controller.dart`, which holds the tried list, the switch count and the `switching` guard, and `failure_suggestions.dart`, the failure-area widget.
- **Changed (export presentation):** the failure branch of `result_screen.dart` shows the message, then a "Checking options" state or the items, then the fixed actions. It derives the run spec when `formatSwitched` is set.
- **Changed (flow):** `app_flow.dart` `_CropStep` gets `onSwitchToJpeg` (re-render, then start with the override), `onEditTarget` (pop to the target route and clear the tried list) and, after FEAT-008, `onTryFill`.

```mermaid
flowchart LR
  CS[_CropStep] -->|request, or request+jpeg override| CC[CompressionController]
  CC --> SVC[CompressionService] --> RUN[CompressionRunner worker]
  RUN -->|phase 1: PNG failure, early| CC
  RUN -->|phase 2: planJpeg probe -> JpegProbe| CC
  CC --> RS[ResultScreen failure branch]
  RS --> ENG["suggest (pure)"]
  SC[SuggestionController: tried list] --> ENG
  RS -->|tap JPEG| CS
```

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `CompressionRunner` / `_workerMain` | data | PNG path: phase 1 runs `planPng` without its inline probe. On `PNG_ABOVE_MAX` or `PNG_BELOW_MIN` the worker `port.send`s `_Early(failure)`, then runs phase 2, the probe (section 4). The time box is a `Timer(probeTimeBox)` on the main isolate that sets the shared cancel flag. The buffer is freed in the existing `finally` after the worker exits | Changed |
| `_BoundEncoder` | data | Sends progress only in phase 1. Otherwise the controller's `Done` state would be overwritten by `Running` | Changed |
| `planPng` | domain | Drops `prepareForJpegProbe` and the inline probe. It still returns `jpegWouldFit` from one pass at `qFloor`, config A, used as a gate (section 4) | Changed |
| `CompressionService` | data | Passes `onFailureEarly` through. On success adds `qualityLowered` (via `qualityLowered()`) and `formatChanged` (when `request.formatSwitched`). Logs once, at the final result, as today | Changed |
| `suggest()` | domain (pure) | `(reason, direction, targetFormat, fitWithBorders, probe, probeFlattened, tried, switches) → SuggestionSet {items ≤ 2, noneLeft}`, following the catalog in PRD section 5 | New |
| `qualityLowered()` | domain (pure) | `format == jpeg && paddingBytes == 0 && quality != null && quality < qWarn`. Quality is always ≥ `qFloor` on success (FR-17), so the band is `[qFloor, qWarn)` | New |
| `SuggestionController` | state | Memory-only `tried: Set<(OutputFormat, bool fit)>`, `switches`, `switching`. `markTried`, `clear()`. Cleared on edit target, choose another photo, start over and leave | New |
| `CompressionController` | state | `start(request)` cancels and awaits an in-flight probe first. `onFailureEarly` sets `CompressionDone(f, probing: true)`. The final result sets `CompressionDone(f, probing: false)`. `cancel()` also stops a probe | Changed |
| `OutcomeMessages` | presentation | New `TOO_DEGRADED` text (FR-3). The size line is left out when `closestBytes == null` (today `?? 0` prints "0 KB": a bug against AC-1.5). Adds notice texts and item labels with their semantics labels | Changed |
| `FailureSuggestions` widget | UI | Message (live region, as today), then "Checking options" or the items, then Edit target, Choose another photo and Back. One polite announcement when the items are ready | New (design gate, section 11) |
| `ResultScreen` failure branch | UI | Hosts the widget. Uses `spec.withFormat(jpeg)` for FEAT-006 rows when `formatSwitched` is set | Changed |
| `_CropStep` | UI / flow | `onSwitchToJpeg`: `switching` guard, re-render the current crop, then `start(spec.request(px, format: jpeg, formatSwitched: true))`. `onEditTarget`. Later `onTryFill` | Changed |
| `OutcomeLog` | data | `suggestion(SuggestionCode)` writes `exactsize.suggestion code=SUG_…`. `qualityLowered` is filtered from `notices=` the same way FEAT-008 filters `bordersAdded` | Changed |

## 4. API contracts
In-process Dart only. There is no network API.
```dart
// compression_result.dart
enum Notice { narrowRange, paddingAdded, transparencyFlattened, /*FEAT-008*/ bordersAdded, qualityLowered, formatChanged }
enum JpegProbe { notRun, fits, fitsLowQuality, noFit, skipped }   // enum only (FR-5)
CompressionFailure { …existing…; JpegProbe probe = JpegProbe.notRun; bool probeFlattened = false }

// compression_request.dart
CompressionRequest { …existing…; bool formatSwitched = false }       // set only by the JPEG switch

// compression_runner.dart / compression_service.dart
Future<PlanResult> run(request, {cancel, onProgress, void Function(CompressionFailure)? onFailureEarly});

// suggestions.dart (pure)
const qWarn = 60;                          // [Assumption]; build test: qFloor < qWarn <= 100
const probeTimeBox = Duration(seconds: 8); // [Assumption]; = NFR-1 p95
const maxSwitches = 2, maxItems = 2;
enum SuggestionKind { formatJpeg, modeFill, tipPhoto }
SuggestionSet suggest(SuggestionInput in);           // items ordered per catalog, ≤ maxItems
bool qualityLowered(OutputFormat f, int? quality, int paddingBytes);

// target spec (FEAT-005), additive [Assumption: TargetSpec owns request()]
CompressionRequest request(NativePixelBuffer px, {OutputFormat? format, bool formatSwitched = false});
TargetSpec withFormat(OutputFormat f);    // a copy; the typed spec is never replaced
```

**Probe (phase 2) contract, in the worker:**
1. Run it only when `reason ∈ {PNG_ABOVE_MAX, PNG_BELOW_MIN}` and the tried list does not already hold `(jpeg, mode)`. The controller passes a `probe: bool` on the request, so a switched or already-tried run never probes.
2. For `PNG_ABOVE_MAX` with `jpegWouldFit == false`, return `noFit` without phase 2 (FR-5 "reuse"). This gate can only hide a fit, never claim one. NFR-3 is safe either way.
3. Otherwise run `flattenForJpeg(px)` (the same step a JPEG run does first), then `planJpeg(encoder, window)`: the same window, floor, DPI and metadata encoder. `ReadyToWrite` maps to `fits`, or `fitsLowQuality` when `qualityLowered(...)`. `PlanFailed` maps to `noFit`. The bytes are dropped in the worker and never written.
4. A cancel (user leave or `start()`) or a time-box expiry throws `_Cancelled` inside phase 2. It is caught there and gives `skipped`. An allocation failure also gives `skipped`. In every case the worker exits with the phase-1 failure plus `probe`. A probe failure is never shown as a run failure.
5. `probeFlattened` is the boolean that `flattenForJpeg` returns (FR-8). It is not logged.

**Phase-1 timing.** The early message arrives right after the PNG encode. That is earlier than today, where the inline probe pass came first, so FR-2 and AC-1.4 hold.

## 5. Data model
Memory only, with no persistence and no migration.
| Entity | Where | Lifetime |
|---|---|---|
| `JpegProbe`, `probeFlattened` | `CompressionFailure` in `CompressionDone` | Until the next run or leave |
| Tried list `(format, fit)` and `switches` | `SuggestionController` | Cleared on edit target, choose another or start over (`_chooseAnother`), target-route pop, and crop session `end()`. **Kept** on Back to crop and Try Fill (same photo and spec, PRD FR-15) |
| Format override | Only inside the one `CompressionRequest`, plus `CompressionDone.formatSwitched` | Ends with that run. Cancel pops to the crop step and the override disappears with the request (AC-2.5) |
State survives rotation, font and language changes because it lives in Riverpod notifiers, not widgets (FR-22). A rebuild never calls `start()` again, as today.

## 6. Integrations
None. The plan adds no dependency, SDK or network call. libjpeg-turbo (ADR-002) and the Dart PNG encoder are reused as they are.

## 7. Security & privacy
- **PCI-DSS / Bangladesh Bank:** N/A. The feature handles no money, card data, token or credential (PRD section 10). Tests use synthetic images and `[PLACEHOLDER]` names only.
- **On-device and offline:** the probe runs inside the existing worker. There is no network call, and the FEAT-016 airplane matrix gains the rows "PNG too big → JPEG switch" and "signature PNG too small".
- **Logs, enum only:** the compression line is unchanged. The new `exactsize.suggestion code=` line carries only the `SUG_*` and `PROBE_SKIPPED` codes. `NOTICE_FORMAT_CHANGED` appears as the notice name. `qualityLowered` is **filtered** from `notices=`. That is stricter than PRD section 5 allows: the flag is derived from the quality number, and R1 has no use for it. The quality integer is read only inside `qualityLowered()` and the existing `CompressionSuccess`. A log-capture test runs every flow and asserts that no line contains a digit outside the fixed prefix.
- **Pixels:** the probe reuses the one native buffer, with no second copy. `planJpeg` bytes are dropped in the worker, and no probe file exists (AC-9.3). The buffer is freed in the runner's `finally` after the probe, and a leak test covers cancel and time-out (ADR-003).
- **Operator devices (AC-9.4):** `SuggestionController.clear()` runs on every exit path, and a widget test opens two photos one after the other.
- **Ads (FEAT-025):** no failure, probe or suggestion data goes to any SDK, and no ad slot appears in the failure area.

## 8. Requirement coverage
| Req | How it is met | Verified by |
|---|---|---|
| FR-1 | Engine and widget are used only for the 6 size reasons. Other reasons keep today's branch | Widget test per reason |
| FR-2 | Early failure from phase 1. Fixed actions are enabled from the first frame and during `probing` | Widget test: actions enabled while `probing` |
| FR-3 | New ARB key for `TOO_DEGRADED`. `closestBytes` at the floor is an [Assumption] that T01 checks. If it is not, the size sentence is left out (PRD OQ-7) | Unit test on `size_search` and message test |
| FR-4 | `suggest()` pure, table-driven, ≤ `maxItems` | Table tests (NFR-8) |
| FR-5 | Probe phase 2 = `planJpeg` on the same buffer, with the `jpegWouldFit` gate | Runner tests and truth corpus |
| FR-6 | JPEG item only for a PNG target with probe `fits`/`fitsLowQuality`. Tap → re-render → one run with the override | Widget and flow test |
| FR-7 | `Notice.formatChanged` from `request.formatSwitched`. FEAT-006 compares against `spec.withFormat(jpeg)`. The typed spec is untouched | Flow test: target step still PNG (AC-2.4) |
| FR-8 | `probeFlattened` → caveat line | Engine table |
| FR-9 | `fitsLowQuality` → "at lower quality", no number | Engine table |
| FR-10 | Engine branch on `fitWithBorders`. The input is `false` until FEAT-008 ships, then `failure.notices.contains(Notice.bordersAdded)`. The tap calls `onTryFill` (pop to crop, `setMode(fill)`, no run) | Table now; flow test after FEAT-008 |
| FR-11 | The engine has no Fill→Fit or JPEG→PNG item kind | Table test |
| FR-12 | Edit target is always present. `onEditTarget` pops to the target route, which keeps its values (FEAT-005) | Widget test |
| FR-13 | Reuses `achievedKb` and its direction rounding. A direction line follows | Message tests |
| FR-14 | `tipPhoto` item for the three too-big reasons, with Choose another photo | Engine table |
| FR-15 | `SuggestionController` tried list, `maxSwitches`, `noneLeft` → "we've tried…" | Engine table and 4-tap sequence test (AC-7.3) |
| FR-16 | `qualityLowered()` → `Notice.qualityLowered`, shown by FEAT-006's notice loop | Unit and widget tests |
| FR-17 | No floor change. Corpus test asserts that every exported JPEG, including switched runs, has quality ≥ `qFloor` | Corpus test |
| FR-18 | Banned-stem test over `app_en.arb` FEAT-015 keys. Translations go through `/l10n-translate` | String test |
| FR-19 | Worker isolate, one probe per run, cancel flag, `probeTimeBox`, `skipped` on OOM/time-out/cancel | Runner tests with the `wrapEncoder` hook (slow and OOM encoders) |
| FR-20 | Enum-only `OutcomeLog`. Bytes dropped in the worker. Buffer freed in `finally` | Log-capture and leak tests |
| FR-21 | Existing live region for the message. One `SemanticsService.announce` when `probing` becomes false. No focus move | Widget semantics test |
| FR-22 | State in notifiers. `start()` identity guard as today | Rotation and locale widget test |
| FR-23 | About 14 ARB keys with ICU placeholders and `_iso` wrapping. Six languages via `/l10n-translate` | l10n checks |
| FR-24 | `SuggestionController.switching` set before the re-render. The controller's `Running` guard as today | Double-tap test |
| FR-25 | None of the Won't items is built | Review |
| NFR-1 | Early failure, one probe of ≤ 10 passes, skipped at `probeTimeBox` | Timing on the API 28 and latest 2 GB emulators, best effort |
| NFR-2 | No second buffer. The probe adds JPEG scratch only (< 60 MB) [Assumption] | Memory run at 2 MP and 24 MP |
| NFR-3 | Probe and switched run both call `planJpeg` after `flattenForJpeg`. The switched run uses re-rendered pixels, so this depends on the renderer being deterministic [Assumption] | Byte-compare of two renders and the truth corpus (AC-2.7) |
| NFR-4 | 48 dp targets, reflow at 200%, no colour-only status, reduced-motion "Checking options" | Widget tests and one emulator screenshot per state |
| NFR-5 | No network | FEAT-016 matrix rows |
| NFR-6 | Six languages, "AI-reviewed only" | `/l10n-translate` log |
| NFR-7 | Section 7 | Log-capture test |
| NFR-8 | Pure `suggest()` and `qualityLowered()`. FEAT-004, FEAT-006 and FEAT-007 suites pass, except the `png_plan` tests changed on purpose (inline probe moved) | CI |
| NFR-9 | Constants in `suggestions.dart`, with a test asserting `qFloor < qWarn <= 100` | Unit test |
| NFR-10 | API 28 and latest emulators. Real devices remain a [Hypothesis] | Emulator runs |

## 9. Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| The crop re-render is not byte-identical to the first render, so "probe fits" does not guarantee the switched run fits (NFR-3) | Low [Fact](docs/features/FEAT-002-crop-resize/prd.md, AC-8.3: same source, crop, target, app version and device give identical buffers) | High | T-task: render the same session twice and compare bytes. If they differ, fall back to the alternative below (keep the buffer for the switched run) |
| `CropScreen` keeps its render inputs in widget state, so `_CropStep` cannot re-render without a refactor [Assumption, not read; note: `cropRect` and `upscaleFactor` are already `CropController` getters [Fact](lib/features/crop/presentation/crop_controller.dart, lines 67–68)] | Med | Med | Spike first (≤ 0.5 d). Lift the render call into `CropController` |
| `closestBytes` for `TOO_DEGRADED` is not the size at the floor (OQ-7) | Med | Low | Test it. Leave the number out if it is not |
| `onProgress` during phase 2 overwrites `Done` with `Running` | High if missed | Med | Phase flag in `_BoundEncoder` and a test |
| A new `start()` during an in-flight probe runs two workers and holds two buffers | Med | Med | `start()` cancels and awaits the probe |
| `planJpeg` takes 10 passes at 24 MP and goes past `probeTimeBox` | Med | Low | `skipped` is treated as no suggestion. Message and actions stay |
| The FEAT-008 notice is not added on failures, so the Fill input has no source | Med | Low | Change request to FEAT-008 (section 10) |
| The failure screen grows in design or font reflow | Med | Med | Lean impeccable pass, one screenshot per state |
| Effort overrun, as in earlier features (×2 history) | Med | Med | Cut order: FR-16, FR-14, FR-9, FR-8 |

## 10. Decisions and change requests
**ADRs:** relies on ADR-001 (Riverpod/isolates), ADR-002 (libjpeg-turbo) and ADR-003 (buffer ownership). The ownership rule is unchanged: the runner still frees the buffer, just after phase 2. **No new ADR.** ADR-008 stays free.

**Change requests (listed, not applied):**
- **FEAT-004 → v1.4:** (a) the PNG probe moves to a cancellable phase 2 that uses the full `planJpeg`, and `jpegWouldFit` becomes the gate; (b) a probe for `PNG_BELOW_MIN`; (c) `Notice.qualityLowered`, `Notice.formatChanged` and `CompressionRequest.formatSwitched`; (d) the early-failure callback on `run`/`compress`; (e) a distinct `TOO_DEGRADED` message, with the size sentence left out when `closestBytes` is null; (f) the `OutcomeLog` suggestion line and the `qualityLowered` filter.
- **FEAT-006 → next minor:** FR-20 "failure state unchanged" becomes "failure state gains the FEAT-015 area". The two new notices show in the notice area. The Format row uses the run's spec.
- **Also needed (not asked, flagged):** **FEAT-008**, add `bordersAdded` to failures as well as successes, and `CropController.setMode` callable on return. **FEAT-002**, re-render the current crop on request. **FEAT-007**, its failure branch changes, and its suite is the regression gate.

**Design gate:** the failure area is a real screen. Before any UI task the Product Owner is told, and the screen gets the lean impeccable pass (Material 3, one short pass, no comps, one emulator screenshot per state: probing, items, none-left, `TOO_DEGRADED`). Engine, runner, messages and strings can proceed before it.

**Effort re-estimate:** **about 1.7 pw** [Assumption], against 1.2 in the PRD and 0.8 in the roadmap:
| Part | pw |
|---|---|
| Runner phase 2, cancel/time-box, gate | 0.3 |
| Messages and notices | 0.1 |
| Engine, tried list and tests | 0.2 |
| Re-render and switch flow, including the spike | 0.25 |
| Failure screen with design pass, a11y and FEAT-007 regression | 0.4 |
| Fill wiring (after FEAT-008) | 0.1 |
| l10n | 0.15 |
| `qWarn` tuning, timing and truth corpus | 0.2 |

Musts only: about 1.3 pw.

## 11. Deliberately left out
- **The alternative: keep the buffer alive for the switched run.** The runner would not free the buffer on PNG size failures and would hand it to a `ProbeHandle`. The switched run would then reuse the exact probed pixels, so it is truthful by construction and needs no re-render. The cost: an ADR-003 ownership change (an ADR), a buffer held while the user reads the screen (24 MP ≈ 96 MB), and more leak paths. Use it only if the determinism test fails.
- **Cache the probe's JPEG bytes and write them on tap.** It would be fastest and true by construction, but it contradicts FR-5 ("return only fits or not") and FR-6 ("run again"), and it keeps image-derived bytes for longer.
- **A separate probe run on re-rendered pixels.** It needs no runner change, but it adds a render (slower, which risks NFR-1) and breaks FR-19's "reuse the pixel buffer".
- A mode probe, export-anyway, a user floor, per-kind floors, computed sizes and help links (FR-25).

## 12. Open questions
Product Owner approved 1.0 on 2026-12-01 without answering, so each recommendation below is the decision.
- **OQ-T1:** Is filtering `qualityLowered` out of logs (stricter than PRD section 5) acceptable? Recommendation: yes.
- **OQ-T2:** `probeTimeBox` = 8 s (the NFR-1 p95). Should it be shorter on 2 GB devices? Recommendation: tune it in the timing task.
- **OQ-T3:** Is config A at `qFloor` the smallest JPEG the search can make? If not, the `jpegWouldFit` gate only misses suggestions and is never untrue. Recommendation: keep the gate and measure the miss rate on the corpus.
- **OQ-T4:** Does Back from the failure screen to crop count as "leave" for the tried list? This plan says no (same photo and spec). The PO can override.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve); OQ-T1 to OQ-T4 closed with their recommendations |
