---
id: FEAT-010-TASKS
title: DPI metadata setting — Implementation Tasks
status: Approved
version: 1.0
updated: 2026-12-05
links: [FEAT-010, FEAT-010-TECH, FEAT-005, FEAT-011, FEAT-016, FEAT-016-CLAIMS, FEAT-018, FEAT-019, ADR-001, ADR-002]
---

# FEAT-010 — Implementation Tasks

Milestone: R1 Phase B (MVP, Could; last in Phase B, first to cut, PRD OQ-1). Work top to bottom, one task at a time.

Sizes: **XS** < 0.1 d, **S** ≈ 0.25 d, **M** ≈ 0.5 d; total ≈ 1.5 d (0.3 pw). Each task is one commit on its own: tick its box, add a `docs/CHANGELOG.md` line, commit. Files, contracts and test names are in tech sections 3, 4, 5 and 8; tasks point there instead of repeating them.

**Decisions used:** PRD 1.0 OQ-1 to OQ-5 (build as cheap parity; no check-screen row; field plus preset fill; collapsed under "More options"; range 1–1,200). Tech 1.0: OQ-6 option A (keep the `notCovered` `dpi` entry), OQ-T1 accepted (fifth key is `targetMoreOptions`), OQ-T2 left to the design pass (T04). No new ADR, package, permission or native code.

**Preset path is fixture-only.** No shipped preset in `assets/presets/presets.json` has a DPI today (tech section 5), so every preset-with-DPI test uses `test/presets/fixtures/test_library.json`. No shipped data is edited for this feature.

**Device runs:** emulator **Medium_Phone_API_36.1** (`-memory 2048`); run `adb devices` first, start it only if none is listed, never kill it (CLAUDE.md, Budget). Test data is synthetic only.

## Decision gates
| Gate | Task | Passes when | Blocks |
|---|---|---|---|
| G1 Design go | T04 | The Product Owner was told before any design work, said go, and the lean impeccable pass is recorded under Design notes | T05 |
| G2 Screenshots | T06 | The Product Owner accepts the three emulator screenshots (collapsed; opened with preset value and note; error) | T07 to T09 |
| G3 PRD re-approval | T08 | The Product Owner types `/approve FEAT-005` and `/approve FEAT-011` on the minor changes | Feature cannot be marked Implemented |
| G-final | T09 | Full suite, analyze, privacy gates and CI green; run recorded below | Release of the field |

## Tasks

### - [x] FEAT-010-T01 — Domain and engine: TargetInput/TargetSpec `dpi`, validation, request, round-trip tests
- **Implements:** FR-1, FR-2, FR-3, FR-4, FR-5, FR-6, FR-11, FR-13, NFR-1, NFR-5, NFR-6 · **ADRs:** ADR-001, ADR-002
- **Depends on:** —
- **Size:** M (≈ 0.45 d)
- **Scope:** `target_input.dart` (`TargetField.dpi` last, `TargetInput.dpi`, `DpiError`/`DpiMessage`), `target_spec.dart` (`int? dpi`, `request`, `withFormat`, `==`/`hashCode`, `minDpi`/`maxDpi`, `toString` still redacted), `validate_target_input.dart` (DPI block reusing the FEAT-005 number reader); unit tests in `target_types_test` and the existing validation test; runner tests and round-trip tests in `test/features/metadata/output_allow_list_test.dart` (FR-8 group). No encoder change.
- **Done when:** validation rows pass: 1 and 1200 valid; 0, 1201 and a 20-digit paste give `outOfRange`; "300.5", "300,5", "1,000", "1.000" give `notWhole`; "-5" and "٣٠٠" give the same outcome the KB field gives for that text; empty gives no error and `request(...).dpi` is null; `request` and `withFormat` carry `dpi`; `toString` of input, spec and `DpiError` holds no DPI number. Engine: JPEG read-back at 1, 300, 1200 gives units 1, X = Y = DPI; JPEG with and without DPI has the same length and the same pass count; PNG has exactly one 21-byte `pHYs`; PNG exhaustive 1..1200 arithmetic rounds back to the entered value, encode/read at 1, 300, 1200; PNG near the ceiling (`wrapEncoder` fake) ends in FEAT-004's failure state with `pHYs` kept; two runs with DPI are byte-identical; allow-list tests pass with DPI set; existing golden cases (no DPI) unchanged. `flutter analyze` clean.

### - [x] FEAT-010-T02 — Presets: `dpi`, `applyTo`, `notesFor`, preset row, library-rule constants
- **Implements:** FR-5 (KB-only presets), FR-7, FR-8 (note filter), NFR-6 · **ADRs:** ADR-001
- **Depends on:** T01
- **Size:** S (≈ 0.2 d)
- **Scope:** `preset_types.dart` (`PresetSpec.dpi`, `applyTo` sets `'$dpi'` or `''` for full and KB-only specs, `notesFor(TargetInput)`, `matches` unchanged, doc comments on `NotCovered`/`DpiNote`); `preset_row.dart` iterates `notesFor`; `test/presets/library_rules.dart` uses `minDpi`/`maxDpi`; `preset_types_test`, `preset_row_test`. Fixture library only.
- **Done when:** applying the fixture spec with DPI sets the field to its value; a spec without DPI empties it (also after one with DPI); a KB-only spec with DPI sets it; `notesFor` keeps the DPI note only while the field reads `Whole(dpi)` and drops it after edit or clear; clearing DPI keeps the applied row "form · kind" and the FEAT-008 background note (`matches` on five values); library rules still reject 0 and 1201; `assets/presets/presets.json` unchanged in `git diff`.

### - [x] FEAT-010-T03 — English strings in `app_en.arb`
- **Implements:** FR-8, FR-9, NFR-4 (English) · **ADRs:** —
- **Depends on:** —
- **Size:** XS
- **Scope:** `lib/l10n/app_en.arb`: new `targetLabelDpi`, `targetDpiHelper`, `targetDpiOutOfRange(min, max)`, `targetDpiNotWhole`, `targetMoreOptions`; changed `presetNoteDpi(dpi)` (same key and placeholder, PRD section 8 text, `@description` citing FEAT-010 FR-8); gen-l10n output; `preset_strings_test` English expectation. Other languages untouched here (T07).
- **Done when:** gen-l10n runs clean; English returns the PRD section 8 texts exactly; placeholders carry no bidi marks or formatting in the ARB; `preset_strings_test` passes for English; `flutter analyze` clean.

### - [x] FEAT-010-T04 — Design gate (G1): tell the Product Owner, one lean impeccable pass
- **Implements:** NFR-2 (design input), tech OQ-T2 · **ADRs:** —
- **Depends on:** T03
- **Size:** XS (≈ 0.1 d)
- **Scope:** Stop and tell the Product Owner that real UI on the target step starts next (CLAUDE.md). After the go: one short impeccable pass on Material 3 with the booth theme; no image comps, no reviewer subagents, no multi-round critique. Decide toggle placement, open/close rules (opens when non-empty or errored, before `requestFocus`), and whether DPI joins the Next/Done chain after Max (OQ-T2). Record the result in the Design notes section below. No code.
- **Done when:** the Product Owner's go is noted with its date; Design notes hold placement, open rules, focus chain and the three states to screenshot; nothing under `lib/` changed.

### - [x] FEAT-010-T05 — UI: DPI field in "More options" on the target step
- **Implements:** FR-1, FR-2, FR-7, FR-8, FR-9, NFR-2, NFR-6 · **ADRs:** ADR-001
- **Depends on:** T01, T02, T03, T04 (G1)
- **Size:** M (≈ 0.4 d)
- **Scope:** `target_screen.dart` (collapsed section, field with label and helper, `_continue`, `_copyFromForm`, focus incl. `TargetField.dpi`, section opens before focus), `target_messages.dart` (`DpiError` texts, `NumberFormat.decimalPattern` inside isolates as `OutcomeMessages`); target screen widget tests and an accessibility widget test. Per Design notes only.
- **Done when:** widget tests pass: fresh step continues with the field empty; invalid DPI blocks Continue, opens the section and focuses the field with the message shown; applying the fixture preset fills the field, opens the section and shows the note; clearing or editing hides the note; applying a preset without DPI empties it; helper text visible. Accessibility test passes at `textScaler` 2.0: visible and screen-reader label, helper and error read with the field, error has icon plus text, toggle and field ≥ 48 dp, no overflow. `flutter analyze` clean.

### - [x] FEAT-010-T06 — Screenshot acceptance gate (G2)
- **Implements:** NFR-2 (visual check), FR-9 · **ADRs:** —
- **Depends on:** T05
- **Size:** XS
- **Scope:** Debug build on the emulator; one screenshot per state: collapsed; opened with a preset value and its note; error. The preset state needs a spec with DPI, which only the test fixture has: add a demo target `integration_test/dpi_demo.dart` (test code only, as FEAT-026's `remove_ads_demo.dart`) that overrides the preset library provider with the fixture and opens the target step in each state; shipped `presets.json` is never edited. Screenshots stay out of the repo.
- **Done when:** the Product Owner accepts all three screenshots (date noted under Design notes); any requested fix lands in T05's files before the tick; `assets/presets/presets.json` unchanged.

### - [x] FEAT-010-T07 — Translations es, pt, hi, id, ar and the old-sentence locale test
- **Implements:** FR-8, NFR-4 · **ADRs:** —
- **Depends on:** T03, T06 (G2)
- **Size:** S (Product Owner runs; ≈ 0.15 d)
- **Scope:** The Product Owner runs `/l10n-translate` for es, pt, hi, id, ar (one language at a time) on the 5 new keys and changed `presetNoteDpi`; log in `docs/l10n/ai-review-log.md`; status `AI-reviewed only`. Add a locale test pinning the six old "does not set DPI" sentences; extend the digits test in `preset_strings_test` to the DPI strings.
- **Done when:** all six ARB files hold the same keys, placeholders and ICU as `app_en.arb`; "DPI" untranslated; Arabic uses digits 0-9; the locale test passes and fails if any language still returns its old sentence; the log has one entry per language; no doc or UI text says "native".

### - [x] FEAT-010-T08 — Doc changes: FEAT-005, FEAT-011, FEAT-016 claims (G3)
- **Implements:** FR-12, FR-7/FR-8 (doc side) · **ADRs:** —
- **Depends on:** T05
- **Size:** XS (≈ 0.1 d)
- **Scope:** `FEAT-005` PRD 1.1 → 1.2 and `FEAT-011` PRD 2.0 → 2.1 (minor; status `Under Discussion`; sections and change-log lines exactly as tech section 10); `FEAT-016` `claims.md` 0.7 → 0.8 (stays `Proposed`): section 1 wording rule "No text may say the DPI label makes a portal accept the file (FEAT-010 FR-12)" and a section 6 checklist line; `docs/CHANGELOG.md`.
- **Done when:** `git diff` shows only those files and edits; both PRDs read `Under Discussion` with one new change-log line each; the Product Owner is told `/approve FEAT-005` and `/approve FEAT-011` are needed (G3).

### - [x] FEAT-010-T09 — Final verification (G-final)
- **Implements:** FR-10, FR-12 (checklist), NFR-3, all FR/NFR regression · **ADRs:** ADR-001, ADR-002
- **Depends on:** T01–T08
- **Size:** XS
- **Scope:** `flutter analyze`; full `flutter test`; FEAT-016 privacy scans and FEAT-018 `tool/metadata/check_output.dart` on a JPEG and a PNG exported with DPI on the emulator; FEAT-016 checklist line for FR-12 on in-app and store text; push; record the CI run below.
- **Done when:** analyze clean and all tests green, incl. FEAT-006 check tests (three rows, FR-10); scans clean; `check_output` passes both exports; `pubspec.yaml`, `pubspec.lock` and Android/iOS manifests unchanged across the feature; CI green; Test record filled.

## Design notes
**G1, 2026-12-05.** The Product Owner said go ("yes start"). One lean impeccable pass (mode Operate: precision and restraint, the FEAT-005 booth "order slip" kept as it is). Per the Product Owner's budget rule there was no interview, no comps and no reviewer; the screenshots in T06 are the check.

- **Placement:** inside the plate, last, after Format and its error line. DPI is part of the spec the user is filling in, so it belongs on the slip, not under the hints or near Continue. Nothing above it moves.
- **Toggle:** one full-width row, at least 48 dp: "More options" in `labelLarge`, `expand_more` icon at the end, turning 180° when open (no animation beyond the icon turn; reduced motion skips it). It uses the preset row's InkWell pattern on the plate, not `ExpansionTile` (its dividers and theme fight the booth). Semantics: one button node with its expanded state.
- **Open rules:** the section is open when the user opened it, or the DPI text is not empty (a preset filled it, or the user came back), or the DPI error is visible. While the field holds a value or an error the section cannot fold: the row stays as a plain header with no icon and is not a button, so a value that changes the file is never hidden. Clearing the field makes the row a toggle again (still open). Open state lasts for the screen's life; a fresh screen with an empty field starts folded.
- **Field:** the same number field as Min and Max (Barlow Condensed 24, tabular figures, LTR digits, filled, outlined), label "DPI (optional)", no unit suffix (the label names it), helper "A label stored in the file. It does not change the pixels." (wraps, up to 3 lines), not required. Error line below it with the same icon-and-text `_ErrorLine`.
- **Keyboard chain (OQ-T2):** Max keeps "Done"; DPI does not join the Next chain, so the common path is unchanged. The DPI field has its own "Done".
- **Continue with a bad DPI:** errors are revealed, the section is forced open in the same frame, then focus moves to the DPI field after that frame, and its message is announced like the other fields.
- **Preset note:** stays where FEAT-011 shows it, in the preset block above the plate; the field below shows the value.
- **200% and RTL:** the toggle label wraps and the icon stays at the end; the field already handles RTL digits.
- **Screenshots for T06:** (1) folded: fresh step with width, height and Max filled; (2) opened with preset value 200 and its note visible; (3) error: DPI 1201 after Continue, section open, "Enter a DPI between 1 and 1,200." under the field.

**G2, 2026-12-05.** Four phone screenshots (868ac42e, demo target `integration_test/dpi_demo.dart` with synthetic form data): folded; preset with the DPI note; preset scrolled to the field holding 200 with the row as a plain header; error "Enter a DPI between 1 and 1,200.". The Product Owner accepted them, no fixes. Test build uninstalled.

## Test record
- **2026-12-05, G-final:** commit `17b9ffb` pushed to main; CI run 47546376570 green (Analyze, test, build; Native tree shaking; Integration tests on API 28 emulator, which include the FEAT-018 metadata matrix with a DPI 300 export through the real pipeline and `checkFile`). Local: `flutter analyze` clean, 1233 host tests pass, privacy tests pass. `pubspec.yaml`, `pubspec.lock`, the Android manifest and Gradle file unchanged since the FEAT-010 tasks were approved (`361c0ab`). FR-12 checklist line added to the claims register for the release candidate.

## Traceability
| Requirement | Tasks |
|---|---|
| FR-1 | T01, T05 |
| FR-2 | T01, T05 |
| FR-3 | T01 |
| FR-4 | T01 |
| FR-5 | T01, T02 |
| FR-6 | T01 |
| FR-7 | T02, T05, T08 |
| FR-8 | T02, T03, T05, T07, T08 |
| FR-9 | T03, T05, T06 |
| FR-10 | T09 (no change; existing tests) |
| FR-11 | T01 |
| FR-12 | T08, T09 |
| FR-13 | T01 |
| NFR-1 | T01 |
| NFR-2 | T04, T05, T06 |
| NFR-3 | T09 |
| NFR-4 | T03, T07 |
| NFR-5 | T01 |
| NFR-6 | T01, T02, T05 |

## Instructions for Claude Code
- Read `prd.md` and `tech.md` before starting a task; ADR-001 and ADR-002 only if a task touches their area.
- Implement only the current task; tick its box, add a `docs/CHANGELOG.md` line, commit it alone.
- Stop at each gate and wait for the Product Owner.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft |
| 1.0 | 2026-12-05 | Approved; T06 screenshots use a committed demo target with the test fixture |
