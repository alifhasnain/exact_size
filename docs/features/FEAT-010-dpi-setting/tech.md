---
id: FEAT-010-TECH
title: DPI metadata setting — Technical Plan
status: Approved
version: 1.0
updated: 2026-12-05
links: [FEAT-010, FEAT-004, FEAT-005, FEAT-011, FEAT-015, FEAT-016, FEAT-016-CLAIMS, FEAT-018, FEAT-019, ADR-001, ADR-002]
---

# FEAT-010 — Technical Plan

## 1. Summary
The engine already writes DPI; only the target layer is missing. `TargetInput` gains a `dpi` text, `validateTargetInput` reads it with FEAT-005's number reader, `TargetSpec` gains `int? dpi`, and `TargetSpec.request` passes it to `CompressionRequest.dpi`, which the runner already hands to both encoders on every pass [Fact](lib/features/compression/data/compression_runner.dart lines 118, 305, 311). Presets keep their `notCovered` `dpi` entry and it is read as the form's DPI (OQ-6, option A). The DPI note on the target step shows only while the field still holds that number. No new package, native code, permission, persistence or ADR.

## 2. Architecture impact
No new module, route or provider. Changes stay inside `features/target` (domain + screen), `features/presets` (apply and note filter) and the ARB files. Compression, export and preview code is untouched.

```mermaid
flowchart LR
  P[PresetSpec.applyTo: dpi from DpiNote] --> I[TargetInput.dpi text]
  U[DPI field, collapsed 'More options'] --> I
  I --> V[validateTargetInput: 1..1200] --> S[TargetSpec.dpi]
  S -->|request / withFormat| R[CompressionRequest.dpi] --> E[TurboJpegEncoder JFIF / DartPngEncoder pHYs]
```

## 3. Components
| Component | Layer | Change | New / changed |
|---|---|---|---|
| `target_input.dart` | domain | `TargetField.dpi` (last, after `format`, so W, H, Min, Max keep focus order); `TargetInput.dpi` (default `''`) in ctor, `copyWith`, `text`, `withText`, `==`, `hashCode`; `DpiError(DpiMessage)` with `enum DpiMessage { outOfRange, notWhole }` | Changed |
| `target_spec.dart` | domain | `int? dpi`; `request` passes `dpi: dpi`; `withFormat` copies `dpi`; `==`/`hashCode` include it; `toString` stays redacted; `const minDpi = 1, maxDpi = 1200` | Changed |
| `validate_target_input.dart` | domain | DPI block: `Empty` → null; `Whole` in 1..1200 → value; `NotWhole` → `notWhole`; `Whole` out of range or `NotNumber` → `outOfRange` | Changed |
| `target_form_controller.dart` | state | None: `setText`, `reveal`, `revealAll`, `fill` already work per `TargetField` | Unchanged |
| `target_messages.dart` | UI | `DpiError` case: range text with `NumberFormat.decimalPattern` + isolates (as `OutcomeMessages`), whole-number text | Changed |
| `target_screen.dart` | UI | DPI field in a collapsed "More options" section; opens when the field is non-empty (preset fill, Back) or has a visible error; `_continue`, `_copyFromForm` and focus include `TargetField.dpi` | Changed (design pass) |
| `preset_types.dart` | domain | `PresetSpec.dpi` getter (first `DpiNote`); `applyTo` sets `dpi` (`'$dpi'` or `''`) for full and KB-only specs; `notesFor(TargetInput)` drops the `DpiNote` unless the field reads `Whole(dpi)`; `matches` unchanged (five values) | Changed |
| `preset_row.dart` | UI | Iterate `spec.notesFor(input)` instead of `spec.notCovered` | Changed |
| `test/presets/library_rules.dart` | CI | Use `minDpi`/`maxDpi` instead of literals 1, 1200 | Changed |
| `lib/l10n/app_*.arb` | l10n | 5 new keys, `presetNoteDpi` changed (section 5) | Changed |

## 4. API contracts
No network API. Dart contracts:
```
TargetSpec({width, height, minKb, maxKb, format, int? dpi})      // dpi null = write nothing (FR-3)
CompressionRequest request(PixelBuffer, {format, formatSwitched, probe})  // now passes dpi
TargetSpec withFormat(OutputFormat f)                            // keeps dpi (FR-5)
int? PresetSpec.dpi;  Iterable<NotCovered> PresetSpec.notesFor(TargetInput current)
```
Errors: `TargetInputInvalid.errors[TargetField.dpi] = DpiError(outOfRange | notWhole)`; never silently dropped (FR-2).

## 5. Data model
- **In memory only:** `TargetInput.dpi` (raw text) in `targetFormProvider`, `TargetSpec.dpi` (int) on the run. Nothing persisted (FR-11).
- **Encoding (unchanged code):** JPEG via es_codec `dpi:` → JFIF APP0 units 1, X = Y = dpi, same length [Fact](test/features/metadata/output_allow_list_test.dart lines 253-267). PNG via `img.PngPhysicalPixelDimensions.dpi(d)` → one 21-byte `pHYs`, unit metre, `round(d × 39.3701)` [Fact](image-4.13.1 lib/src/formats/png/png_info.dart lines 95, 121-124). Read-back `ppm × 0.0254`: the constant differs from 1/0.0254 by 2.1e-6, so the error is ≤ (0.5 + 1200 × 2.1e-6) × 0.0254 ≈ 0.0134 DPI and always rounds to the entered value; 300 → 11811 → 299.9994. Proved by an exhaustive 1..1200 test, not assumed.
- **Preset data, OQ-6 decision: option A, keep `notCovered: [{code: dpi, dpi: N}]` and read it as the form's DPI.** No schema, parser or data change; `library_rules.dart` already enforces 1..1200 [Fact](test/presets/library_rules.dart line 100). The shipped `assets/presets/presets.json` has no `dpi` entry today [Fact](grep, 17 forms); only `test/presets/fixtures/test_library.json` has one. Doc comments on `NotCovered`/`DpiNote` say the DPI entry is now applied. Option B (a spec-level `dpi` field, drop the `dpi` code) reads better but changes the parser, CI rules, fixture and 4 test files for no behaviour; because no shipped spec has DPI, switching later costs the same, so it is not an ADR.
- **Strings (en; the other five via `/l10n-translate`, `AI-reviewed only`):** `targetLabelDpi` "DPI (optional)", `targetDpiHelper`, `targetDpiOutOfRange(min, max)`, `targetDpiNotWhole`, `targetMoreOptions` (the section toggle OQ-4 needs). Screen-reader label: the visible label is reused (PRD section 8 assumption), so the PRD's fifth key becomes `targetMoreOptions` (OQ-T1). Changed: `presetNoteDpi(dpi)`, same key and placeholder, new text and `@description` citing FEAT-010 FR-8. Placeholders are formatted and isolated in code, never in the ARB.

## 6. Integrations
None new. es_codec (libjpeg-turbo) and pinned `image` 4.13.1 (ADR-002) are used as today. No data leaves the device.

## 7. Security & privacy
PCI-DSS, money and credentials: N/A. DPI is not personal data, but a preset's DPI could hint at a form: it lives only in session memory, `TargetInput`/`TargetSpec`/`Whole` `toString` stay redacted, `DpiError.toString` prints only the enum name, no logs, crash keys or counters. The file gains only the JFIF density bytes or one `pHYs` chunk, proved by FEAT-018's allow-list tests (FR-13).

## 8. Requirement coverage
| Requirement | How it is met | Test |
|---|---|---|
| FR-1 | Optional `TargetInput.dpi = ''`; `Empty` gives no error | validation unit; widget: fresh step continues |
| FR-2 | `readNumber(cleanNumberText())` reuse; 1..1200; two errors; Continue blocked | validation unit rows (0, 1, 1200, 1201, 20 digits, "300.5", "300,5", "1,000", "-5", "٣٠٠") |
| FR-3 | Empty → `TargetSpec.dpi == null` → `request.dpi == null` → encoder path as today | `target_types_test` `r.dpi isNull`; golden cases unchanged |
| FR-4 | Existing encoders; only route is `CompressionRequest.dpi` | existing FR-8 tests + round-trip (FR-13) |
| FR-5 | `request` passes dpi (switched run uses `request(format: jpeg)` [Fact](lib/app_flow.dart line 153)); `withFormat` copies it; `applyTo` sets it for KB-only specs | unit: `request`, `withFormat`, KB-only `applyTo` |
| FR-6 | Encoders write DPI on every pass, so the gate measures real bytes; no fallback path exists | runner: JPEG with/without DPI same length and pass count; PNG near ceiling via `wrapEncoder` fake → failure, `pHYs` kept |
| FR-7 | `applyTo` sets or empties `dpi`; value validated on Continue | `preset_types_test`; widget: apply, clear, apply other |
| FR-8 | `presetNoteDpi` new text; `notesFor` filter on the target row; list row unchanged | `preset_strings_test`; locale test that no language equals its old sentence; `preset_row_test` |
| FR-9 | `helperText: targetDpiHelper` | widget |
| FR-10 | No change to FEAT-006 | existing check tests stay green |
| FR-11 | Session-only provider; redacted `toString` | `target_types_test`: `toString` of input and spec holds no DPI number |
| FR-12 | Wording rule added to the FEAT-016 register plus a release-checklist line (section 10) | manual checklist |
| FR-13 | Allow-list golden + FR-8 tests already run with DPI; add round-trip | JPEG read-back 1, 300, 1200; PNG exhaustive 1..1200 arithmetic + encode/read 1, 300, 1200 |
| NFR-1 | No extra pass; +0 B JPEG, +21 B PNG | runner pass count; length diff tests |
| NFR-2 | Same `MergeSemantics` field pattern, icon + text error, toggle ≥ 48 dp, 200% text | a11y widget test (labels, error read with field, `textScaler` 2.0) |
| NFR-3 | No package, permission or network | FEAT-016 scans stay green |
| NFR-4 | 5 new + 1 changed key in 6 ARB files via `/l10n-translate`; "DPI" untranslated; digits 0-9 | `/l10n-translate` mechanical checks (keys, placeholders, ICU); digits test in `preset_strings_test` extended to the DPI strings |
| NFR-5 | Deterministic encoders | runner twice with DPI, byte-identical |
| NFR-6 | As listed above | — |

## 9. Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| A language keeps the old "does not set DPI" sentence (gen-l10n falls back or a draft lags) | Medium | High (FR-8, false statement) | Test pins the six old strings and fails if any locale still returns one; translation task before release |
| Putting DPI into `PresetSpec.matches` would drop the applied row and FEAT-008's background line when the user clears DPI | Medium | Medium | `matches` stays on five values; DPI only filters its note; test that clearing DPI keeps "form · kind" and the background note |
| Collapsed section hides a preset value or an error; focus goes to a hidden field | Medium | Medium | Section opens when the field is non-empty or errored, before `requestFocus`; widget test |
| PNG rounding with 39.3701 misreads at some DPI | Low | Low | Exhaustive 1..1200 test |
| PNG 21 bytes push a file over Max | Low | Low | FEAT-004 failure state; user can clear DPI; no special code |
| Users think DPI improves quality, or that the label satisfies a portal | Medium | Medium | Helper text (FR-9), FR-12 wording rule, closed-test question; feature is first to cut (OQ-1) |
| `notCovered` name misleads future maintainers | Low | Low | Doc comments; option B stays cheap while no shipped spec has DPI |

## 10. Decisions and doc changes
- No new ADR: nothing here is costly to reverse. Relies on ADR-001 (Flutter, Riverpod) and ADR-002 (libjpeg-turbo, pinned `image`).
- **UI design gate:** the DPI field and the "More options" toggle are real UI on the target step. Before that task starts, the Product Owner is told, and it gets one lean impeccable pass (Material 3 on the booth theme, no comps, one emulator screenshot per state: collapsed, opened with preset value and note, error). This plan does not design it.
- **FEAT-005 PRD 1.1 → 1.2 (minor), status Under Discussion:** section 8 gains the DPI rows; target model gains optional `dpi`. Change log: `| 1.2 | <date> | Clarification for FEAT-010: optional DPI field (collapsed under More options) and its validation rows; TargetSpec carries dpi. Scope of FEAT-005 unchanged. |`
- **FEAT-011 PRD 2.0 → 2.1 (minor), status Under Discussion:** FR-11 apply also sets or empties DPI; FR-14 the DPI line on the target step shows only while the field holds the spec's DPI; AC-5.1 and section 8 note text; section 9 "Spec has a DPI rule" row. Change log: `| 2.1 | <date> | FEAT-010: a spec's DPI fills the DPI field (OQ-6: notCovered dpi entry kept as the form's DPI); DPI note now "ExactSize adds it to the file", shown on the target step only while the field holds that DPI (FR-11, FR-14, AC-5.1, sections 8, 9). |`
- **FEAT-016 claims.md (Proposed, 0.7 → 0.8):** a wording rule under section 1, "No text may say the DPI label makes a portal accept the file (FEAT-010 FR-12)", and a section 6 checklist line to review store and in-app text for it.

## 11. Deliberately left out
DPI row on the check screen (OQ-2); EXIF/XMP resolution; reading the source photo's DPI; cm/mm conversion; saving DPI in custom presets (FEAT-012, OQ-7); a separate screen-reader-only string; an automated "no portal claim" text scan (manual checklist instead); schema change for presets (option B).

## 12. Open questions
- **OQ-T1** (Accepted with the plan, 2026-12-05.) Confirm the fifth new key is the "More options" toggle label and the screen-reader label reuses "DPI (optional)" (PRD section 8 allowed merging).
- **OQ-T2** Placement of the toggle and whether DPI keeps the Next/Done chain after Max: decided in the design pass.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft; OQ-6 decided as option A (keep `notCovered` dpi entry) |
| 1.0 | 2026-12-05 | Approved; OQ-T1 accepted, OQ-T2 left to the design pass |
