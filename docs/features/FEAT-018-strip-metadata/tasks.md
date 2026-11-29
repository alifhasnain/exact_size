---
id: FEAT-018-TASKS
title: Strip location and EXIF metadata on export — Implementation Tasks
status: Approved
version: 1.0
updated: 2026-11-28
links: [FEAT-018, FEAT-018-TECH, FEAT-016, FEAT-016-CLAIMS, FEAT-019, ADR-001, ADR-002, ADR-004]
---

# FEAT-018 — Implementation Tasks

Milestone: R1 Phase A (MVP, Should; last Phase A item). Work top to bottom, one task at a time.

Sizes: **XS** < 0.1 d, **S** ≈ 0.25 d or less, **M** ≈ 0.5 d; each task is one PR. Files, contracts, fixture contents and test names are in tech sections 2, 4, 5, 6 and 8; tasks point to them instead of repeating them.

**Decisions used:** PRD 1.0 OQ-1 to OQ-6 at their defaults (FR-11 sentence in the explainer and register only; no ICC; no keep-metadata option; no runtime self-check; HEIC only where decoded). Tech 1.0 "Decided 2026-11-28": OQ-T1 FEAT-016 FR-3 cap 150 → 160, FR-11 sentence unchanged, no C8 retranslation; OQ-T2 gallery row manual at G-final; OQ-T3 0.55 pw, share-in row automated. No new ADR.

**No new screen.** FR-11 adds one sentence to existing body text in the privacy explainer (part (d)). No impeccable design pass is planned; one emulator screenshot at 200% (NFR-5) is accepted by the Product Owner at G-final.

**Test devices and pushes:**
- Local device runs use the emulator **Medium_Phone_API_36.1** (`-memory 2048`). Run `adb devices` first; start it only if none is listed; never kill it (CLAUDE.md, Budget).
- **API 28 runs only in CI** (existing `crop_data_matrix` and share-in steps; no `ci.yml` edit).
- **Three pushes only: P1 (after G1), P2 (after G2), P3 (after G-final).** Run `flutter analyze` and `flutter test` locally before each. Commits between pushes stay local.
- **API 28 share-in flake:** `pick_share_test` failed once on API 28 (FEAT-014 P1). A failed CI integration job may be re-run once; a repeat failure means stop and report to the Product Owner.
- Test data is synthetic only: generated fixtures, `[CANARY-<FIELD>]` tokens, GPS `[GPS-PLACEHOLDER]` = 0/1, source name `[SOURCE-NAME-PLACEHOLDER]`. No real photo, coordinate, name, serial or log excerpt in the repo or in these docs (NFR-6). Tools and drivers print IDs, names and offsets only.

## Decision gates
| Gate | Task | Passes when | If it fails / what it blocks |
|---|---|---|---|
| G0 FEAT-016 re-approval (OQ-T1) | T01 → Product Owner | The Product Owner types `/approve FEAT-016` on the 160-word cap change (status becomes `Approved`; after T08 lands, `/approve FEAT-016 implemented` restores `Implemented`, since all FEAT-016 tasks stay ticked) | **Blocks T08** (the cap constant and the new key). M1 and M2 do not wait |
| G1 Host guard | T05 | `flutter analyze` and `flutter test` green locally; `git diff test_support/crop_fixtures` shows only new `meta_*` files and their manifest rows. Then push **P1**; CI build job green | Blocks T06. Stop and report on a red CI job |
| G2 Real path | T07 | `crop_data_matrix` and `pick_share_test` green on API 36.1 with HEIC rows run; logcat scans clean; local `flutter analyze`, `flutter test`. Then push **P2**; CI API 28 emulator job green with HEIC run or "N/A on this API" printed (one re-run allowed, see above) | Blocks T08 |
| G-final Claim | T10 | 200% explainer screenshot accepted; FR-12 PASS on release-build JPEG and PNG exports pulled with `adb`; gallery manual row passed (OQ-T2, also AC-6.3); six-locale copy tests green; local `flutter analyze`, `flutter test`. Then push **P3**; CI green | T10 stays unticked; C11 must not be relied on in any store text until it passes |

## Tasks

### - [x] FEAT-018-T01 — FEAT-016 PRD: explainer cap 150 → 160 words (docs only)
- **Implements:** FR-11 (enabler), tech OQ-T1 · **ADRs:** —
- **Depends on:** —
- **Size:** XS (≈ 0.05 d)
- **Scope:** `docs/features/FEAT-016-on-device-privacy/prd.md` only: FR-3 cap 150 → 160; minor version bump 1.1 → 1.2 (the PRD is `Implemented` today); `updated: 2026-11-28`; status `Under Discussion`; one Change log line ("FR-3 cap 160 for FEAT-018 FR-11, tech OQ-T1 decided 2026-11-28"). No test, code or `claims.md` change here (the test constant moves in T08). Committed locally, pushed with P1.
- **Done when:** `git diff` shows only that file, with exactly those five edits; status reads `Under Discussion`; the Product Owner is told that `/approve FEAT-016` (G0) is needed before T08.

### - [x] FEAT-018-T02 — `check_output.dart`: allow-list parsers, signature and canary scan, FR-12 CLI
- **Implements:** FR-1, FR-2, FR-3 (signatures, canary list), FR-4, FR-12, NFR-3, NFR-8 · **ADRs:** ADR-002
- **Depends on:** —
- **Size:** M (0.5 d)
- **Scope:** `tool/metadata/check_output.dart` (tech section 4: `Problem`, `checkJpeg`, `checkPng`, `checkFile`, `signatureHits`, `canaryHits`, `canaries`, `main`); `test/features/metadata/output_allow_list_test.dart` with the parser and CLI self-tests only (planted byte buffers built in the test).
- **Done when:** `flutter test test/features/metadata/output_allow_list_test.dart` passes with: each planted case of tech section 8 row FR-1/FR-2/FR-4 (APP1, APP2, APP13, APP14, non-0x20 COM, DRI, RST, bytes after EOI, 1×1 JFIF thumbnail, APP0 length 18; PNG `tEXt` … `iDOT`, two `pHYs`, `pHYs` after IDAT, data after IEND) gives exactly one Problem with the PRD section 8 rule and name (AC-5.3); a minimal valid JPEG and PNG give none; empty, unknown-magic and truncated input each give one Problem (NFR-8, AC-5.4); `main` exits 0 / 1 / 2 on a pass, a fail and an empty file, and its stdout holds no path, payload or canary token; the file imports only `dart:io` and `dart:typed_data` (NFR-3). `flutter analyze` clean.

### - [x] FEAT-018-T03 — Seeded synthetic fixtures and the canary-presence test
- **Implements:** FR-3 (sources), FR-6 (fixtures), NFR-6, NFR-8, AC-1.1, AC-1.2, AC-2.2, AC-2.4 (inputs) · **ADRs:** ADR-004
- **Depends on:** T02 (Dart canary list)
- **Size:** M (0.5 d)
- **Scope:** `tool/gen_crop_fixtures.py` (`meta_*` entries, TIFF/EXIF writer, XMP, IPTC, MPF and PNG chunk splicers, self-check; tech section 5) run with the pinned `tool/crop_fixtures_requirements.txt`; `test_support/crop_fixtures/meta_camera.jpg`, `meta_trailer.jpg`, `meta_text.png`, `meta_camera.heic`, `MANIFEST.md` rows; canary-presence test in `output_allow_list_test.dart`.
- **Done when:** the generator's self-check passes (every canary present, Pillow reads each `meta_*` back); `git diff test_support/crop_fixtures` shows only the new `meta_*` files and their manifest rows (no existing hash changed); each manifest SHA-256 matches its file; the host test passes (each Dart canary present in its fixture, `zTXt` inflated) and fails when a fixture is missing or a canary ID is added without a fixture (NFR-8); if pillow-heif rejects `xmp=`, the HEIC is Exif-only and the XMP-in-HEIC row is recorded N/A in the Test record.

### - [x] FEAT-018-T04 — Host checks: golden outputs, FR-8 DPI, determinism, FR-9 names
- **Implements:** FR-1, FR-2, FR-4, FR-8, FR-9, NFR-1, NFR-2, AC-4.1, AC-5.1 · **ADRs:** ADR-002
- **Depends on:** T02
- **Size:** S (0.25 d)
- **Scope:** `output_allow_list_test.dart` (every `goldenCases` output incl. padded and `dpi300`; DPI null / 200 / 300 via `TurboJpegEncoder`, `DartPngEncoder` and once via `CompressionRunner` with padding; two encodes byte-equal); `test/features/export/presentation/export_controller_test.dart` FR-9 test (tech section 8). No change to encoders, `ExportName` or `TempFiles`.
- **Done when:** `flutter test test/features/metadata/ test/features/export/` passes with: every golden output passes `checkFile`; JPEG with DPI has the same length and differs only at offsets 13–17 (units 1, X = Y = DPI); PNG is +21 bytes with one `pHYs` after IHDR (units 1, ppu = round(DPI / 0.0254)), rest identical (AC-5.1); two encodes of the same pixels are byte-identical (NFR-2); saved and share-copy names match `ExportName.pattern`, temp name matches `^[0-9a-f]{32}\.(jpg|png)$`, none contains `[`, `_`, `SOURCE`, `PLACEHOLDER` or `IMG` (AC-4.1); the metadata test file's wall time is recorded in the Test record and is under 10 s (NFR-1).

### - [x] FEAT-018-T05 — FR-7 source guard (scan rules and package deny set) — gate G1, push P1
- **Implements:** FR-7, AC-5.2, NFR-8 · **ADRs:** ADR-002
- **Depends on:** T03, T04
- **Size:** S (0.25 d)
- **Scope:** `test/privacy/whole_tree_scan_test.dart` (`metadataWriterRules`, `scanMetadataWriters`, `*.g.dart` skipped, import-scoped `exif` rules; tech section 6); `test/privacy/reviewed_packages_test.dart` (`metadataWriterPackages` against `runtimePackages`, one verified reason per entry; tech section 6 list is a [Hypothesis] to check). Then G1 and **P1**.
- **Done when:** both tests pass on the tree with 0 hits; self-tests plant each pattern once and each fails with "Metadata writer [NAME] found at [FILE]. Follow FEAT-016 FR-12 and FEAT-018."; the existing read forms (`this.exif`, `exif: exif`, `ExifInterface.new$1`) give no hit; a planted deny-listed package name fails; each deny entry has a one-line reason; G1 passes (see gates) and P1 CI build job is green, recorded in the Test record.

### - [x] FEAT-018-T06 — Emulator metadata matrix and logcat canary scan
- **Implements:** FR-3, FR-5, FR-6 (camera and file routes, HEIC), FR-10, NFR-2, NFR-8, NFR-9, AC-1.1, AC-1.2, AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-3.1, AC-3.2, AC-6.4 · **ADRs:** ADR-004
- **Depends on:** T05 (G1, P1)
- **Size:** M (0.5 d)
- **Scope:** `integration_test/metadata_matrix.dart` (rows of tech section 8 FR-6, FR-5, NFR-2; HEIC rule; minimum row count); `integration_test/crop_data_matrix.dart` (`group('metadata', metadata.main)`); `test_driver/push_fixtures_driver.dart` (`adb logcat -c` before, `canaryHits` on `adb logcat -d` after, IDs only, non-zero exit on a hit). If importing `tool/` fails in the device build, apply the tech risk fallback (file in `test_support/`, two-line `tool/` wrapper).
- **Done when:** on API 36.1, `crop_data_matrix` via `push_fixtures_driver` passes with: every `meta_*` row accepted by the probe (not CORRUPT) and its JPEG and PNG outputs passing `checkFile`, `canaryHits` and `signatureHits`; `orient_1..8`, `orient_0`, `orient_9` outputs 120×80, red quadrant top-left; `orient_missing` READY with no error code (AC-2.3); `meta_trailer` output ends at EOI (AC-2.4); HEIC rows run and upright (AC-2.1); each `meta_*` row's two renders have equal SHA-256 (NFR-2); the row count is at least the tech NFR-8 minimum; the logcat scan reports 0 hits; one throwaway run with a synthetic canary written by `adb shell log` makes the driver exit non-zero (logcat cleared after). Output holds row IDs and PASS/FAIL only.

### - [x] FEAT-018-T07 — Share-in row with logcat scan — gate G2, push P2
- **Implements:** FR-6 (share-in), FR-10, NFR-9, AC-1.3 (share-in half), AC-6.4 · **ADRs:** ADR-004
- **Depends on:** T06
- **Size:** S (0.25 d)
- **Scope:** `test_driver/share_intent_driver.dart` (second MediaStore item `meta_camera.jpg`, request kind `meta`, logcat clear and scan); `integration_test/pick_share_test.dart` (one test: accepted source compressed to JPEG and PNG, both checked). Then G2 and **P2**.
- **Done when:** on API 36.1 `pick_share_test` passes via `share_intent_driver` with both outputs passing `checkFile` and no canary, and the logcat scan reports 0 hits; existing share-in tests still pass; G2 passes; P2 CI API 28 emulator job green with HEIC run or "N/A on this API" printed (at most one re-run of a failed job; a repeat failure means stop and report); results recorded in the Test record.

### - [x] FEAT-018-T08 — English sentence `privacyFileDetails`, part (d) line, copy tests
- **Implements:** FR-11, NFR-5 (code), AC-6.2 (English rule) · **ADRs:** ADR-001
- **Depends on:** G0 (`/approve FEAT-016` typed by the Product Owner), T07 (G2)
- **Size:** S (0.15 d)
- **Scope:** `lib/l10n/app_en.arb` key `privacyFileDetails`, English exactly as PRD FR-11, `@description` from tech section 6; `flutter gen-l10n`; `privacy_screen.dart` part (d) body `'${l.privacyCopies} ${l.privacyFileDetails}'` (one line); `test/privacy/privacy_copy_test.dart` (cap constant 160, key count 16, `isPartBody` change, new banned phrases, AC-6.2 rule; tech section 2). **English only.** The six-locale presence test is expected red locally until T09; commit locally, push nothing until it is green (P3).
- **Done when:** `flutter gen-l10n` passes; `privacy_copy_test.dart` English checks pass (total ≤ 160 words, 16 keys); a planted English value with "metadata" and no `C11` in its description fails with the PRD section 8 message; planted "no metadata" and "untraceable" fail the banned-phrase check; existing privacy screen tests pass with part (d) showing both sentences; the only expected failure is the six-locale presence check.

### - [x] FEAT-018-T09 — Translate `privacyFileDetails` (es, pt, hi, id, ar) — Product Owner runs `/l10n-translate`
- **Implements:** FR-11, NFR-4, AC-6.2 (six languages) · **ADRs:** —
- **Depends on:** T08
- **Size:** S (0.1 d; Product Owner run time extra)
- **Scope:** hand-off: the Product Owner types `/l10n-translate <lang>` for es (es-419), pt (pt-BR), hi, id, ar (MSA, Western digits), one language at a time, vendored `localize-*` skills only. Reviewer brief (tech section 6): keeps "the file ExactSize saves", not the original; "location" never becomes "GPS"; no "anonymous", "no metadata", "untraceable" or "changed the original". Only app strings go to the model. Status `AI-reviewed only`. One commit with all six ARBs closes the T08 red.
- **Done when:** the key is in all six ARBs; `untranslated_messages.json` has no `privacyFileDetails`; `docs/l10n/ai-review-log.md` has one entry per language marked `AI-reviewed only`; `privacy_copy_test.dart` passes in full (six-locale presence, banned phrases, cap); `flutter test` green locally.

### - [x] FEAT-018-T10 — C11 claim, release checklist, G-final checks — gate G-final, push P3
- **Implements:** FR-6 (gallery), FR-11 (register), FR-12 (release run), NFR-1, NFR-5, NFR-7, AC-1.3 (gallery half), AC-1.4 (saved side), AC-6.1, AC-6.3 · **ADRs:** —
- **Depends on:** T09
- **Size:** S (0.2 d)
- **Scope:**
  - `docs/features/FEAT-016-on-device-privacy/claims.md` via its FR-12 change procedure: row C11 (tech section 6, names `output_allow_list_test`, `metadata_matrix`, share-in row), Location row note, release-checklist line, version bump and Change log line.
  - Screenshot: debug build, privacy explainer part (d), font scale 2.0 (noted and restored), English; saved under `build/feat018_gfinal/`, not committed.
  - Gallery row (OQ-T2) on API 36.1 with a release build (debug-signed): make the synthetic `meta_camera.jpg` visible to the Photo Picker, pick it, export and save once as JPEG and once as PNG, `adb pull` both saved files to a scratch folder outside the repo, run `dart run tool/metadata/check_output.dart <file>` on each. Then delete the pulled files and the device copy, uninstall the build.
  - `git diff --stat <commit before T02> -- lib android pubspec.yaml pubspec.lock` shows only `privacy_screen.dart` and `lib/l10n/` (NFR-1: nothing on the export path).
  - Local `flutter analyze`, `flutter test`, then push **P3**.
- **Done when:** both FR-12 runs print `PASS` (AC-6.3, AC-1.3 gallery, AC-1.4 saved); the 200% screenshot shows the full sentence with nothing clipped and the Product Owner accepts it; C11 lists the tests (NFR-7); the diff check holds; P3 CI green (one re-run rule applies); one `docs/CHANGELOG.md` line per task; the Product Owner accepts the Open items (G-final in the Test record).

## Effort reconciliation
| Tech Effort line | Tech days | Tasks | Task days |
|---|---|---|---|
| `check_output.dart` parsers, CLI, self-tests | 0.5 | T02 M | 0.5 |
| Generator fixtures, self-check, manifest, canary-presence test | 0.5 | T03 M | 0.5 |
| Host golden allow-list, FR-8, FR-9 | 0.25 | T04 S | 0.25 |
| FR-7 scan rules and deny set | 0.25 | T05 S | 0.25 |
| `metadata_matrix`, logcat scan | 0.5 | T06 M | 0.5 |
| Share-in row | 0.25 | T07 S | 0.25 |
| FR-11 key, part (d), copy tests, C11, checklist, translation, G-final | 0.5 | T01 XS 0.05, T08 S 0.15, T09 S 0.1, T10 S 0.2 | 0.5 |
| **Total** | **2.75 d ≈ 0.55 pw** | 10 tasks | **2.75 d ≈ 0.55 pw** |

Accepted figure (tech OQ-T3). Not counted: Product Owner review and `/l10n-translate` time, CI wall time for P1 to P3. Tight: T06 (matrix plus driver change plus fail-closed run) and T10 (release build and manual row).

## Traceability
| Requirement | Tasks | Notes |
|---|---|---|
| FR-1 | T02, T04, T06, T07, T10 | |
| FR-2 | T02, T04, T06, T07, T10 | |
| FR-3 | T02, T03, T06, T07 | |
| FR-4 | T02, T04, T06 | |
| FR-5 | T06 | |
| FR-6 | T03, T06, T07, T10 | Gallery route manual (T10) |
| FR-7 | T05 | |
| FR-8 | T04 | Host only; no caller sets DPI yet |
| FR-9 | T04 | |
| FR-10 | T06, T07 | Logcat only; R1 has no crash SDK |
| FR-11 | T01, T08, T09, T10 | Should |
| FR-12 | T02, T10 | Should |
| NFR-1 | T04 (timing), T10 (diff) | |
| NFR-2 | T04, T06 | |
| NFR-3 | T02 | |
| NFR-4 | T09 | `AI-reviewed only` |
| NFR-5 | T08, T10 | |
| NFR-6 | T03 | All tasks: synthetic data only |
| NFR-7 | T10 | |
| NFR-8 | T02, T03, T05, T06 | |
| NFR-9 | T06, T07 | API 28 in CI at P2 |

| Acceptance criterion | Task (test) |
|---|---|
| AC-1.1, AC-1.2 | T06 (`metadata_matrix`) |
| AC-1.3 | T07 (share-in), T10 (gallery, manual) |
| AC-1.4 | T10 (saved file); shared side see Untraced |
| AC-2.1 | T06 (HEIC rows) |
| AC-2.2, AC-2.4 | T03 (fixtures), T06 |
| AC-2.3 | T06 (data level) |
| AC-3.1, AC-3.2 | T06 |
| AC-4.1 | T04 (`export_controller_test`) |
| AC-5.1 | T04 |
| AC-5.2 | T05 |
| AC-5.3 | T02 (planted cases) |
| AC-5.4 | T02, T03 |
| AC-6.1 | T10 (`claims.md` C11) |
| AC-6.2 | T08 (English rule), T09 (six languages) |
| AC-6.3 | T10 (gallery row) |
| AC-6.4 | T06, T07 (logcat scans) |

**Untraced (no task covers it fully):**
- AC-1.4 shared side: the file a receiving app reads is not FR-12-checked on a device; it rests on FEAT-007 FR-3 byte-equality tests and the T04 share-copy name test.
- AC-2.3 "no message shown": the matrix checks data (READY, no error code), not the UI; no metadata message exists to show.
- Gallery route runs only manually on API 36.1, never on API 28.
- HEIC on devices that cannot decode it: residual risk accepted (PRD OQ-6).
- FR-11 "only while the tests pass for the release candidate" and the PRD section 3 per-release-candidate metric: process (release checklist line, C11), not enforced by code.
- NFR-5 screen-reader speech: unchanged widget, no TalkBack run planned.
- FR-10 crash reports: R1 has none; logcat is the whole surface checked.

## Open items
1. **T08 to T09 local red.** The six-locale presence check fails between T08 and T09 because the English key lands first. Not a loosened gate; nothing is pushed until it is green (P3).
2. **G0 dependency.** T08 cannot start until the Product Owner re-approves FEAT-016 (`/approve FEAT-016`). M1 and M2 can run meanwhile.
3. **HEIC XMP** may be N/A if pillow-heif 1.1.1 lacks `xmp=` (tech risk); the Exif row still runs.
4. **Deny-list names** are a [Hypothesis] until T05 verifies each; the code rule is the main guard.
5. **API 28 share-in flake** (FEAT-014 P1): one re-run per push, then stop and report.

## Test record
_Filled in by T03 to T10 (date, device or CI run, result). Synthetic fixtures and canary IDs only; no file contents, log lines or personal data; `[PLACEHOLDER]` for anything sensitive._

| Date | Task | Check | Device / run | Result |
|---|---|---|---|---|
| 2026-11-29 | T03 | Generator self-check (20 canaries present, Pillow/pillow-heif read back 120×80); two runs byte-identical; existing 56 hashes unchanged, 4 manifest rows added; pillow-heif 1.1.1 accepted `xmp=`, so the XMP-in-HEIC row runs (not N/A); host canary test passes and fails with `meta_text.png` removed | Dev PC, Pillow 11.3.0, pillow-heif 1.1.1 | Pass |
| 2026-11-29 | T04 | Every `goldenCases` output (incl. padded and `dpi300`, plus COM 4 B and 65,537 B) passes `checkFile`; FR-8 JPEG same length, only offsets 13-17 change; PNG +21 bytes, one `pHYs` after IHDR; runner with padding and DPI passes; NFR-2 two runs byte-identical; FR-9 names match patterns with no banned part. `output_allow_list_test.dart` wall time about 4 s in the runner (14 s with tool startup), under the 10 s NFR-1 budget | Dev PC host `flutter test` | Pass |
| 2026-11-29 | T05 / G1 | FR-7 scan: 0 hits on the tree, 9 planted writer forms each one hit with the PRD message, read forms (`this.exif`, `exif: exif`, `ExifInterface.new$1`) no hit, `*.g.dart` skipped; deny set (6 entries, reasons checked on pub.dev 2026-11-29; `exif` is a reader, kept under FR-10; `exif_kit` added) absent from the runtime closure; local `flutter analyze` clean, `flutter test` 891 passed; fixture diff only `meta_*` and 4 manifest rows; **P1** pushed | CI run 46281804443 (build, tree shaking, API 28 emulator) | Pass |
| 2026-11-29 | T06 | `crop_data_matrix` via `push_fixtures_driver`: 32 rows (4 file-route sources, camera route via FileProvider, `dpi300`, `orient_1..8`, `orient_0`, `orient_9`, each to JPEG and PNG) plus 2 HEIC rows, all probe-accepted, every output passes `checkFile`, `signatureHits`, `canaryHits`; orientations 120×80 upright; `meta_trailer` JPEG ends at EOI; `meta_*` two renders equal SHA-256; logcat scan 0 hits. Planted run (`adb shell log` with the MAKE canary) made the driver exit 1 printing ID `MAKE` only; logcat cleared after. `tool/` import worked in the device build (no fallback) | Emulator Medium_Phone_API_36.1 (API 36) | Pass |
| 2026-11-29 | T07 / G2 | `pick_share_test` via `share_intent_driver`: seeded `meta_camera.jpg` shared from MediaStore accepted, JPEG and PNG outputs pass `checkFile` with no canary; existing share-in checks pass; logcat scan 0 hits. Local `flutter analyze` clean, `flutter test` 891 passed; **P2** pushed. CI API 28: matrix 32 rows plus HEIC 2 rows run (decoded, not N/A), share-in row PASS, both logcat scans 0 hits; no re-run needed | Emulator API 36.1; CI run 46284754639 (build, tree shaking, API 28 emulator) | Pass |
| 2026-11-29 | T08 | `privacyFileDetails` (English, 16 words) in part (d); explainer bodies 157 of 160 words, no sentence over 20; AC-6.2 rule, banned phrases and planted self-tests pass; privacy screen tests pass with both part (d) sentences; local `flutter analyze` clean, `flutter test` 893 passed, 1 expected failure (six-locale presence, until T09). Not pushed | Dev PC host | Pass (expected red until T09) |
| 2026-11-29 | T09 | `/l10n-translate` es, pt, hi, id, ar (typed by the Product Owner): `privacyFileDetails` drafted, blind-reviewed by Sonnet and Haiku per language, revised once; key sets equal English, `flutter gen-l10n` leaves nothing untranslated, `flutter analyze` clean, six-locale presence test green, `flutter test` 894 passed. Status AI-reviewed only (no native speaker); no open items | Dev PC host | Pass |
| 2026-11-29 | T10 | Gallery row (OQ-T2), release build (debug-signed) on API 36.1: synthetic `meta_camera.jpg` pushed to Pictures, picked in the system Photo Picker, exported at 120×80 and saved as JPEG (2,800 B) and PNG (4,851 B); both pulled with `adb` to a scratch folder outside the repo; `dart run tool/metadata/check_output.dart` printed `PASS JPEG` and `PASS PNG` (AC-6.3, AC-1.3 gallery, AC-1.4 saved). Steps driven over adb on the emulator (no personal data on it), not by hand. Pulled files, device copies and the fixture deleted; build uninstalled | Emulator API 36.1 | Pass |
| 2026-11-29 | T10 | 200% screenshot: debug build, English, font scale 1.0 noted, set to 2.0, restored to 1.0; part (d) shows both sentences in full, nothing clipped; `build/feat018_gfinal/explainer_part_d_200pct.png` (not committed). Accepted by the Product Owner 2026-11-30 | Emulator API 36.1 | Pass |
| 2026-11-29 | T10 | C11 row, Location note and FR-12 checklist line in `claims.md` 0.4; NFR-1 diff `0b9258d..HEAD -- lib android pubspec.yaml pubspec.lock` shows only `privacy_screen.dart` (1 line) and `lib/l10n/` | Repo | Pass |
| 2026-11-30 | G-final | Product Owner accepted the 200% screenshot and the Open items (1-4 resolved; 5 stays a standing re-run rule). Local `flutter analyze` clean, `flutter test` 894 passed; **P3** pushed | Product Owner; CI (see next row) | Accepted |
| 2026-11-30 | P3 | CI build, tree shaking and API 28 emulator jobs green, no re-run | CI run 46294397966 | Pass |

## Instructions for Claude Code
- Read `prd.md`, `tech.md`, ADR-002 and ADR-004 before starting a task.
- Implement only the current task, in order; tick its checkbox, commit, and add a line to `docs/CHANGELOG.md` when done. Push only at P1 (T05), P2 (T07) and P3 (T10), after local `flutter analyze` and `flutter test`.
- Stop at every failing gate and report to the Product Owner. T08 waits for G0.
- No change to encoders, padder, `ExportName`, `TempFiles`, `pubspec.yaml`, the manifest or `ci.yml`. Never loosen a scan, banned-phrase list or cap beyond the approved 160.
- Translations only through `/l10n-translate <lang>` typed by the Product Owner, status `AI-reviewed only`.
- Never print or commit a metadata value, canary token in output, file payload or log line. `[PLACEHOLDER]` for every sensitive value.
- Never set a PRD, tech or tasks status to Approved, Rejected or Implemented.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-28 | First draft |
| 1.0 | 2026-11-28 | Approved by Product Owner |
