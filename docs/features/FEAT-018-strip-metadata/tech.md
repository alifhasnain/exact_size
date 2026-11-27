---
id: FEAT-018-TECH
title: Strip location and EXIF metadata on export — Technical Plan
status: Approved
version: 1.0
updated: 2026-11-28
links: [FEAT-018, FEAT-016, FEAT-016-CLAIMS, FEAT-004, FEAT-002, FEAT-001, FEAT-007, FEAT-019, ADR-001, ADR-002, ADR-004]
---

# FEAT-018 — Technical Plan

## 1. Summary
No code changes on the export path. The work is a set of tests and one tool.
- **The tool.** One pure-Dart file, `tool/metadata/check_output.dart`, holds the JPEG and PNG allow-list parsers, the signature scan and the canary list. Run as `dart run tool/metadata/check_output.dart <file>`, it is the FR-12 command. Host tests and integration tests import it, as `test/presets/freshness_test.dart` already imports `tool/` [Fact](test/presets/freshness_test.dart line 7).
- **Fixtures.** Synthetic seeded fixtures are made by the existing Python generator and committed with SHA-256 in `MANIFEST.md`, the same as FEAT-002's fixtures.
- **Host checks** (`flutter test`): the encoders and padder through the allow-list, the FR-8 DPI checks and the FR-9 name test.
- **Emulator checks:** the real decode, crop and compress path for seeded sources (FR-3, FR-5, FR-6), with a logcat canary scan (FR-10).
- **Source guard (FR-7):** it extends FEAT-016's whole-tree scan and reviewed-package test.
- **The one sentence (FR-11):** one new ARB key, shown in the existing "When you save or share" part of the explainer.

## 2. Architecture impact
There is no new module, screen, route, package or permission. `lib/` changes in one line of `privacy_screen.dart` plus the ARB files.

```mermaid
flowchart LR
  G[tool/gen_crop_fixtures.py: meta_* fixtures] --> F[test_support/crop_fixtures/meta_*]
  F --> M[integration_test/metadata_matrix.dart: probe, render, compress]
  F --> S[pick_share_test + share_intent_driver: share-in row]
  C[tool/metadata/check_output.dart: parsers, signatures, canaries, CLI] --> M
  C --> S
  C --> H[test/features/metadata/output_allow_list_test.dart: encoders, DPI, self-tests]
  C --> D[push_fixtures_driver: logcat canary scan]
  W[test/privacy/whole_tree_scan_test.dart + reviewed_packages_test.dart] --> FR7[FR-7 guard]
```

### Files
| File | New / changed | Change |
|---|---|---|
| `tool/metadata/check_output.dart` | New | `checkJpeg`, `checkPng`, `checkFile` → `List<Problem>` (empty = pass), `signatureHits`, `canaryHits`, `const canaries`, `main(args)` (section 4). Imports only `dart:io` and `dart:typed_data` |
| `tool/gen_crop_fixtures.py` | Changed | `meta_*` entries in `small_set()`, a hand-built TIFF/EXIF writer (struct), APP1 XMP, APP13 IPTC, APP2 MPF and PNG chunk splicers (section 5). Its self-check asserts that every canary is present |
| `test_support/crop_fixtures/meta_*.{jpg,png,heic}`, `MANIFEST.md` | New / changed | 4 fixtures and their manifest rows (section 5) |
| `test/features/metadata/output_allow_list_test.dart` | New | Parser self-tests, a check that each canary is present in its fixture, golden-case outputs, FR-8 DPI diff, determinism |
| `test/features/export/presentation/export_controller_test.dart` | Changed | FR-9 test (section 8) |
| `test/privacy/whole_tree_scan_test.dart` | Changed | `metadataWriterRules`, `scanMetadataWriters`, a test and self-tests (FR-7) |
| `test/privacy/reviewed_packages_test.dart` | Changed | `metadataWriterPackages` deny set checked against `runtimePackages`, plus a self-test (FR-7) |
| `integration_test/metadata_matrix.dart` | New | Emulator matrix (section 8, FR-3/5/6, NFR-2) |
| `integration_test/crop_data_matrix.dart` | Changed | `group('metadata', metadata.main)`, so CI runs the matrix with no new CI step |
| `test_driver/push_fixtures_driver.dart` | Changed | `adb logcat -c` before the push. After the run, `adb logcat -d` is searched with `canaryHits`. The driver prints canary IDs only and exits non-zero on a hit (FR-10) |
| `test_driver/share_intent_driver.dart`, `integration_test/pick_share_test.dart` | Changed | Second MediaStore item `meta_camera.jpg`, request kind `meta`, one test that compresses the accepted source to JPEG and PNG and checks the output; logcat canary scan |
| `lib/l10n/app_en.arb` (+5 locales, generated) | Changed | `privacyFileDetails` (section 6) |
| `lib/features/privacy/presentation/privacy_screen.dart` | Changed | Part (d) body becomes `'${l.privacyCopies} ${l.privacyFileDetails}'`. One line, no new widget |
| `test/privacy/privacy_copy_test.dart` | Changed | Key count 15 → 16; `isPartBody` excludes `privacyFileDetails`, which is counted into part (d); banned phrases gain `no metadata`, `metadata removed`, `untraceable`, `stripped`; one AC-6.2 rule (section 6) |
| `docs/features/FEAT-016-on-device-privacy/claims.md` | Changed (at M3) | Claim C11, Location row note, a release-checklist line (section 6) |
| `docs/CHANGELOG.md` | Changed | One line per task |

**Unchanged:** encoders, padder, `ExportName`, `TempFiles`, `pubspec.yaml`, the manifest, `ci.yml`, both reviewed lists, and all other FEAT-016 tests.

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `check_output.dart` | tool / test support | FR-1 to FR-4 checks, signature and canary scan, FR-12 CLI | New |
| Fixture generator | tool (dev host, Python) | Seeded synthetic sources | Changed |
| `output_allow_list_test.dart` | test (host) | Encoder outputs, FR-8, parser self-tests | New |
| `metadata_matrix.dart` | test (emulator) | Real path, FR-3/5/6, NFR-2 | New |
| FR-7 guard | test (host) | Writer calls and writer packages | Changed (FEAT-016 tests) |
| `privacyFileDetails` | presentation (string) | FR-11 sentence | New |

## 4. API contracts
There is no network API. Internal contract (pure Dart, no Flutter or `lib/` import, so `dart run` works offline, NFR-3):

```dart
// tool/metadata/check_output.dart
typedef Problem = ({String rule, String name, int offset}); // rule FR-1..FR-4; name = marker hex, chunk type or signature/canary ID
List<Problem> checkJpeg(Uint8List b);   // FR-1 + FR-3 signatures (pre-scan bytes) + FR-4
List<Problem> checkPng(Uint8List b);    // FR-2 + FR-3 signatures (non-IDAT chunks) + FR-4
List<Problem> checkFile(Uint8List b);   // dispatches on magic; empty/unknown/truncated → one Problem (NFR-8)
List<Problem> canaryHits(List<int> bytes); // whole buffer, also used on logcat text
const canaries = <String, String>{ 'GPS_AREA': '[CANARY-GPS-AREA]', ... };   // ID → token, ASCII
// main: exit 0 "PASS JPEG|PNG"; exit 1 "FAIL FR-n <NAME> at offset <N>" one per line; exit 2 "FAIL unreadable".
// Never prints the path, a segment payload, a text value or a canary token: only IDs, names and offsets.
```

**JPEG rule (FR-1, FR-4).**
- SOI first, then APP0 with length 16, identifier `JFIF\0`, thumbnail 0×0.
- APP0 density is either units 0 with X = Y = 1, or units 1 with X = Y in 1..65535.
- Then any number of COM segments whose payload bytes are all 0x20.
- Then only DQT, one SOF0 and DHT, up to one SOS.
- After SOS, every `FF xx` with xx ≠ 00 must be the EOI at `length − 2`. RST0–7 and DRI fail.
- Messages follow PRD section 8.

The order rule is set membership plus SOI, APP0 and SOS positions, not an exact DQT/DHT order, so a libjpeg-turbo bump does not break it on harmless reordering.

**PNG rule (FR-2, FR-4).** Signature, then IHDR, at most one `pHYs` before the first IDAT, contiguous IDATs, then IEND as the last byte. Any other type fails. Lengths are bounds-checked. CRC is not checked (section 11).

**Signatures (FR-3).** `Exif`, `http://ns.adobe.com/`, `Photoshop 3.0`, `8BIM`, `ICC_PROFILE`, `MPF`. For JPEG they are searched in the bytes before SOS; for PNG, in every chunk except IDAT.

## 5. Data model
Nothing is persisted at runtime. Test fixtures:
- **Committed bytes, not generated at test time.**
  - HEIC needs libheif (pillow-heif), which neither Dart nor the device has.
  - The emulator needs files pushed by the existing `push_fixtures_driver.dart` [Fact](test_driver/push_fixtures_driver.dart line 26).
  - The generator is pinned (Pillow 11.3.0, pillow-heif 1.1.1) [Fact](tool/crop_fixtures_requirements.txt), and every file's SHA-256 is in `MANIFEST.md` [Fact](test_support/crop_fixtures/MANIFEST.md line 18).
  - The fixtures go in `crop_fixtures/` with a `meta_` prefix, so they are pushed with no driver change. The decode and preview matrices list that folder and only print results [Fact](integration_test/decode_matrix.dart line 102), so extra small files are harmless.
- **Fixtures.** All 120×80 arrow pattern (red top-left), so each is a few KB.
  - `meta_camera.jpg`:
    - APP1 Exif from a hand-built TIFF. IFD0: Make, Model, Artist, Copyright, DateTime, Orientation 1. Exif IFD: DateTimeOriginal, OffsetTimeOriginal, BodySerialNumber, LensSerialNumber, CameraOwnerName, MakerNote, ImageUniqueID. GPS IFD: Lat/Lon set to [GPS-PLACEHOLDER] = 0/1, plus GPSAreaInformation and GPSProcessingMethod holding canaries. IFD1: a JPEG thumbnail with different pixels and its own COM canary.
    - APP1 XMP, APP2 ICC_PROFILE (Pillow sRGB profile), APP13 `Photoshop 3.0`/`8BIM` IPTC with a By-line canary.
  - `meta_trailer.jpg`: `meta_camera.jpg` plus an APP2 `MPF` stub, then after EOI a second tiny JPEG and a `[CANARY-TRAILER]` block (motion-photo stand-in, AC-2.4).
  - `meta_text.png`: `tEXt`, `zTXt`, `iTXt` (XMP keyword), `eXIf` (same TIFF writer, its own canaries), `iCCP` and `tIME` (1901-02-03 04:05:06).
  - `meta_camera.heic`: the same Exif payload plus XMP items via pillow-heif [Assumption: pillow-heif 1.1.1 accepts `xmp=`; if not, Exif only and the XMP row is recorded as N/A].
  - **Reused, no new file:** `orient_1..8_exif.jpg` (FR-5), `orient_0_exif.jpg`, `orient_9_exif.jpg` (AC-3.2) and `orient_missing.jpg` (no EXIF, AC-2.3) [Fact](MANIFEST.md lines 35-67).
- **Canaries.**
  - ASCII `[CANARY-<FIELD>]` tokens, one per field (GPS area, GPS method, make, model, body serial, lens serial, owner, artist, copyright, maker note, unique ID, XMP, IPTC, thumbnail COM, trailer, PNG text, PNG zTXt, PNG iTXt, PNG eXIf make).
  - Capture times use the sentinel `1901:02:03 04:05:06` in the valid EXIF format, so `ExifInterface` still parses the orientation.
  - The Python and Dart lists are kept equal by the host test: each canary must be present in its fixture (inflated for `zTXt`). This guards against drift and fails closed (NFR-8).
  - No real photo, coordinate, name or serial (NFR-6).
- **Regeneration.** Re-running the generator must leave existing fixture hashes unchanged. Done-when: `git diff test_support/crop_fixtures` shows only new `meta_*` files and their manifest rows.

## 6. Integrations
- **FEAT-016 scan (FR-7).** It extends `whole_tree_scan_test.dart` rather than adding its own test, so it reuses file walking, comment stripping, floors (fail closed) and the empty exempt list.
  - A second rule list runs over the same roots, skipping `*.g.dart` (generated bindings excluded, PRD FR-7).
  - Patterns, all files:
    - `\b(setAttribute|saveAttributes)\s*\(`
    - `\btj3SetICCProfile\b`
    - `\biccProfile\b`
    - `\btextData\b`
  - Only in files that import `package:image/`:
    - `\.exif(\.\w+|\[[^\]]*\])*\s*=(?!=)`
    - `\bexif\s*:`
    - `\bExifData\s*\(`
  - The import scoping is needed because `heif_meta.dart` and `source_probe.dart` legitimately read `exif` (`this.exif`, `exif: exif`, `ExifInterface.new$1`) [Fact](repo search 2026-11-28). Today there are 0 hits.
  - Message: "Metadata writer [NAME] found at [FILE]. Follow FEAT-016 FR-12 and FEAT-018." Self-tests plant each pattern once and plant the existing read forms (no hit).
  - The roots cover `android/app/src/main/{kotlin,java}`, and those are the only source sets with `.kt` or `.java` today [Fact](glob 2026-11-28).
- **Reviewed metadata-writer packages (FR-7).**
  - A const deny set in `reviewed_packages_test.dart` is checked against the runtime closure that test already computes. The closure covers transitive packages too, which is stronger than reading `pubspec.yaml`.
  - Initial set: `native_exif`, `exif`, `flutter_exif_rotation`, `flutter_image_compress`, `image_picker` [Hypothesis: chosen from package descriptions as able to write or keep EXIF; the implementer verifies each API and records one reason per entry].
  - `image` is allowed (ADR-002) because its writer APIs are covered by the code rule.
- **FEAT-019 (FR-11, NFR-4).**
  - Key `privacyFileDetails`, English from PRD FR-11 (17 words).
  - `@description`: "FEAT-018 FR-11. C11. One plain sentence about the saved file only; never 'anonymous', 'no metadata' or the original photo."
  - Then run `/l10n-translate` once per language (es, pt, hi, id, ar), with status `AI-reviewed only`. The back-translation must keep "the file ExactSize saves" (not the original) and must not turn "location" into "GPS", which `latinTokens` would fail.
- **Claims register (FR-11, AC-6.1), at M3.**
  - New row C11: "The file ExactSize saves does not carry your original photo's location, camera model or time taken". Check: FEAT-018 FR-1 to FR-6 tests (`output_allow_list_test`, `metadata_matrix`, share-in row). Ad-free: True. With ads: "True for the saved file; never generalise to location" (PRD section 10). Check type: code test. Key: `privacyFileDetails`.
  - Location row note: "verified by FEAT-018 C11; still no 'location removed' wording".
  - Release-checklist line: "FR-12 on a release-build export of `meta_camera.jpg` pulled with `adb`: PASS".
  - This is a register change under FEAT-016 FR-12 (new claim), done through its change procedure.
- **AC-6.2 rule.** Any English key whose value matches `metadata|exif|location|time taken|camera model` (case-insensitive) must have `C11` in its description, or the test fails with the PRD section 8 message. Today no English string matches [Fact](search of app_en.arb 2026-11-28).
- **Third parties:** none. No data leaves the device.

## 7. Security & privacy
- **PCI-DSS / Bangladesh Bank:** N/A. No money, card data, token or credential, and no new runtime code. Examples use `[PLACEHOLDER]`.
- **Nothing reads metadata values (FR-10).** No `lib/` read is added. The tool parses structure only, and its output is IDs, marker or chunk names and offsets. The matrix prints row IDs and PASS/FAIL only. The drivers search logcat in memory and print canary IDs, never log lines.
- **Logs:** R1 has no crash SDK (FEAT-016 scan and reviewed list) [Fact](tool/privacy/reviewed_packages.txt). The uncaught-error sink writes enum lines to `debugPrint` [Fact](lib/features/privacy/data/uncaught_error_log.dart), so the logcat dump is the whole log surface checked.
- **Fixtures:** synthetic, canary tokens only (NFR-6). The GPS numbers are 0 ([GPS-PLACEHOLDER]).
- **FR-12 on a user's file:** it runs offline on the dev host and prints no values, so it is safe on a release-candidate file.

## 8. Requirement coverage
**Host or emulator.**
- TurboJPEG loads in host `flutter test`: `file_output_measurer_test` already runs `CompressionRunner` with `NativePixelBuffer` over the golden cases, and CI runs `flutter test` on Ubuntu with the native hook cache [Fact](test/features/preview/data/file_output_measurer_test.dart line 81; .github/workflows/ci.yml lines 36-52).
- The real decode path needs Android, because `SourceProbe` reads orientation through JNI `ExifInterface` and `CropRenderer` uses platform decoders [Fact](lib/features/crop/data/source_probe.dart line 114; ADR-004).
- The emulator matrix runs locally on Medium_Phone_API_36.1 and in CI on API 28 through the existing `crop_data_matrix.dart` step [Fact](ci.yml line 161), which gives NFR-9 with no CI edit.
- 8-bit HEIC decodes on the API 28 CI emulator, because `crop_to_compression` expects the 12 MP HEIC to reach READY there [Fact](integration_test/crop_to_compression.dart lines 57-79).

| Requirement | How it is met |
|---|---|
| FR-1, FR-2, FR-4 | Host: every `goldenCases` output (JPEG incl. padded and `dpi300`, PNG) passes `checkFile`. Self-tests plant APP1, APP2, APP13, APP14, a non-0x20 COM, DRI, RST, bytes after EOI, a 1×1 JFIF thumbnail, APP0 length 18, and the PNG chunks `tEXt`, `zTXt`, `iTXt`, `eXIf`, `iCCP`, `sRGB`, `gAMA`, `cHRM`, `cICP`, `tIME`, `bKGD`, `iDOT`. They also plant two `pHYs`, `pHYs` after IDAT, and data after IEND; each gives exactly one Problem (AC-5.3). Emulator: every matrix output passes |
| FR-3 | Emulator matrix: every output from a `meta_*` source passes `canaryHits` and `signatureHits`. Host: each canary is present in its fixture |
| FR-5 | Matrix: `orient_1..8_exif.jpg` and `orient_0`, `orient_9`, to JPEG and PNG; output decoded with `image` on the device, red quadrant top-left, 120×80, passes FR-1/FR-2 (so no APP1 or orientation tag) |
| FR-6 | Matrix rows, each to JPEG and PNG:<br>• camera route: fixture copied to `<cache>/camera/`, opened by the app's FileProvider `content://` URI, as in `pick_data_matrix` [Fact](integration_test/pick_data_matrix.dart line 25)<br>• file route: `meta_camera`, `meta_trailer`, `meta_text.png`, `orient_missing`<br>• `meta_camera.heic`: when the probe returns `UNSUPPORTED_INPUT`, the row prints "N/A on this API" and is not counted; any other failure fails<br>• share-in: `share_intent_driver` row with a MediaStore URI<br>• gallery: manual at G-final (OQ-T2) |
| FR-7 | Section 6 scan and deny set, with self-tests |
| FR-8 | Host, the same pixels encoded with DPI null, 200 and 300 through `TurboJpegEncoder` and `DartPngEncoder`:<br>• JPEG: same length; differs only at offsets 13–17 (units = 1, X = Y = DPI)<br>• PNG: +21 bytes; one `pHYs` after IHDR with units 1 and ppu = round(DPI / 0.0254), rest identical<br>• also once through `CompressionRunner` with padding; all pass `checkFile`<br>Runs although no caller sets DPI today [Fact](PRD table 1 row 6) |
| FR-9 | In `export_controller_test` with `FakeExportBridge`, save and share once:<br>• saved name and share-copy name match `ExportName.pattern`, with W and H equal to the output size<br>• temp name matches `^[0-9a-f]{32}\.(jpg|png)$`<br>• none contains `[`, `_`, `SOURCE`, `PLACEHOLDER` or `IMG`<br>The test plants the source name `[SOURCE-NAME-PLACEHOLDER]_IMG_20261128_093000.jpg` in the pick state only. No date regex runs on the random parts: 32 hex characters hold 8 consecutive digits in about a third of runs [Hypothesis: (10/16)^8 × 25 windows], so that check would be flaky. "No date" is shown structurally: `ExportName.generate` and `TempFiles.write` take no source or clock argument [Fact](lib/features/export/domain/export_name.dart line 13; lib/features/compression/data/temp_files.dart line 35) |
| FR-10 | No `lib/` read is added. Both drivers clear logcat, then search the whole dump for canaries after the run and fail on any hit (IDs only) |
| FR-11 | Section 6: key, part (d) placement, C11, `/l10n-translate`, AC-6.2 rule |
| FR-12 | `dart run tool/metadata/check_output.dart <file>`; exit codes in section 4. Self-test runs `main` on a pass, a fail and an empty file. Release checklist line (AC-6.3) |
| NFR-1 | No runtime code. Host tests reuse the golden cases [Assumption: < 10 s, measured at T-host] |
| NFR-2 | The matrix renders and compresses each `meta_*` row twice; the SHA-256 values are equal |
| NFR-3 | The tool and tests make no network call; the FEAT-016 scan is unchanged |
| NFR-4 | `/l10n-translate`, `AI-reviewed only` |
| NFR-5 | The sentence sits in existing body text of the explainer, so the 200% layout and screen reader behave as they do today. One emulator screenshot at 200% |
| NFR-6 | Section 5 |
| NFR-7 | Each FR names its test above; C11 lists them |
| NFR-8 | `checkFile` fails on empty, unknown or truncated input. The matrix asserts a minimum row count: 4 sources × 2 + 10 orientations × 2 + 2 DPI rows, HEIC counted apart. The host test fails if a fixture or canary is missing |
| NFR-9 | API 36.1 locally, API 28 in CI via `crop_data_matrix`, and the share-in row via the existing share step |

## 9. Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Explainer word cap: the six bodies total about 140 words [Hypothesis: hand count], and the FR-11 sentence adds 17, over FEAT-016 FR-3's 150 | High | Medium (test fails, FEAT-016 change needed) | OQ-T1 |
| Fixture regeneration changes existing `crop_fixtures` hashes | Medium | Medium | Pinned requirements; manifest diff in the task's Done-when |
| The thumbnail-in-IFD1 and IPTC hand-built bytes are malformed, so the platform decoder rejects the fixture and the row proves nothing | Medium | Medium | The generator self-check reads them back with Pillow. The matrix asserts the probe accepted each `meta_*` row (not CORRUPT) |
| The deny-list package names are wrong or incomplete | Medium | Low | The code rule catches the writer calls anyway; entries verified at T-guard |
| The gallery route is not automated (system Photo Picker) | Certain | Low (same decode code as share-in `content://`) | Manual G-final row with FR-12 (OQ-T2) |
| Importing `tool/` from `integration_test/` fails in the device build [Assumption: relative imports work as they do in `test/`] | Low | Low | Move the file to `test_support/` and keep a two-line `tool/` wrapper |
| The `pillow-heif` XMP write is unsupported | Low | Low | HEIC Exif row still runs; XMP-in-HEIC row recorded N/A |
| A libjpeg-turbo or `image` bump adds a marker or chunk | Low | High | That is the guard's purpose: the host test fails (ADR-002 pinning rule) |
| A future decoder change passes metadata through in a way pixels cannot show | Very low | High | Output is built from pixels; the matrix runs on every CI push |

## 10. Decisions
- Relies on **ADR-002** (pinned encoders: a bump re-runs these checks automatically in `flutter test`), **ADR-004** (decode path), and **ADR-001** (stack and layout).
- **No new ADR.** Everything is tests, a dev tool and one string. Nothing is persisted, and nothing touches a runtime path, package, permission or storage, so removing it takes under a day [Hypothesis]. The costly-to-reverse choices (no ICC, no keep-metadata option, no runtime self-check) are product decisions already settled in the PRD and FEAT-004 OQ-6.
- **Chosen, with the alternative considered:**
  - **Committed fixtures from the existing Python generator, over Dart test-time generation with `image`'s `ExifData`.** Test-time generation would need no Python step, but cannot make HEIC and would mean two generators. Committed fixtures match the push driver and the manifest hashes.
  - **Extend the FEAT-016 scan and package test, over a separate FR-7 test file.** This reuses walking, comment stripping, floors and the exempt process. The cost is a FEAT-018 rule in a FEAT-016 file, so its message names both.
  - **Parsers in `tool/` and imported by tests, over a test-only helper plus a separate CLI.** One definition serves CI, emulator and release checklist.
  - **Matrix inside `crop_data_matrix`, over a new CI step.** No `ci.yml` edit and no extra build.
  - **Sentence appended to part (d) in code, over a seventh explainer part or editing the `privacyCopies` value.** A seventh part needs a title key, layout and design work. Editing `privacyCopies` would retranslate a C8 string and mix check types. The separate key drops out in one line if C11 ever fails.

## 11. Deliberately left out
- Any runtime self-check, post-encode strip or keep-metadata option (PRD OQ-3, OQ-4).
- PNG CRC validation in the tool: FR-2 does not need it, and the existing measurer already rejects bad CRCs on device.
- Automating the system Photo Picker.
- Real vendor motion photos or real camera files.
- A UTF-16 (XP\*) canary family.
- Any change to `ExportName`, `TempFiles` or the encoders.
- `tasks.md` (Stage 7).

## 12. Open questions
**Decided 2026-11-28 at approval (Product Owner approved the recommended answers):** OQ-T1 raise the FEAT-016 FR-3 explainer cap from 150 to 160 words and keep the 17-word FR-11 sentence unchanged (FEAT-016 PRD minor change, its own re-approval; no C8 retranslation); OQ-T2 gallery row manual at G-final; OQ-T3 effort 0.55 pw accepted, share-in row stays automated.

- **OQ-T1 Explainer word cap (needs the Product Owner).** The FR-11 sentence pushes the six bodies to about 157 words, over FEAT-016 FR-3's 150 [Hypothesis: the test counts at T-claim].
  - Default: shorten the sentence to "Files ExactSize saves do not carry your photo's location, camera model or capture time." (14 words). This is still about 154, so it also trims "From then on," from `privacyCopies` (C8), which changes an approved string's translations.
  - Alternative: raise the FEAT-016 FR-3 cap to 160 through its change log.
  - Either way FEAT-016 or the OQ-1 wording changes. The PRD is not edited here.
- **OQ-T2 Gallery row.**
  - Default: manual at G-final. Pick `meta_camera.jpg` through the Photo Picker on the local emulator with a release build, save, `adb pull`, then FR-12 PASS. This also satisfies AC-6.3.
  - Alternative: automate a `Picked(gallery)` delivery of the share-granted MediaStore URI [Hypothesis: the grant outlives the share], about 0.25 d.
- **OQ-T3 Effort.** The estimate below is about 0.55 pw, above the decided 0.4 pw. To hold 0.4 pw, make the share-in row manual (−0.25 d) and run translation in the next `/l10n-translate` batch (−0.25 d). That gives about 2.25 d, still slightly over.
- Product open questions OQ-1 to OQ-6 keep their decided defaults.

## Milestones and gates
Push only at milestones. Local runs use Medium_Phone_API_36.1 (keep it running; start it only if `adb devices` shows none). API 28 runs in CI only.
- **M1 Host guard:** tool, fixtures, host tests, FR-7, FR-9. Gate G1: `flutter analyze` and `flutter test` green locally; manifest diff shows only `meta_*` files. Push, then the CI build job must be green.
- **M2 Real path:** matrix, logcat scan, share-in row. Gate G2: `crop_data_matrix` and `pick_share_test` green on API 36.1 with HEIC rows run. Push, then the CI API 28 emulator job must be green, with HEIC run or N/A printed.
- **M3 Claim:** key, explainer line, copy tests, `/l10n-translate` ×5, C11 and checklist line in `claims.md`, CHANGELOG. Gate G-final:
  - one 200% screenshot of the explainer;
  - FR-12 PASS on release-build exports (JPEG and PNG) pulled with `adb`;
  - gallery manual row (OQ-T2).
  - Push.

## Effort
| Work | Days [Assumption] |
|---|---|
| `check_output.dart` parsers, CLI, self-tests | 0.5 |
| Generator `meta_*` fixtures, self-check, manifest; host canary-presence test | 0.5 |
| Host golden allow-list, FR-8 DPI, FR-9 name test | 0.25 |
| FR-7 scan rules and deny set, self-tests | 0.25 |
| `metadata_matrix` (routes, orientation, HEIC rule, determinism), logcat scan | 0.5 |
| Share-in row (driver plus test) | 0.25 |
| FR-11 key, part (d) line, copy-test changes, C11, checklist line, `/l10n-translate` ×5, G-final | 0.5 |
| **Total** | **2.75 days ≈ 0.55 pw**, over the decided 0.4 pw (OQ-T3) |

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-28 | First draft |
| 1.0 | 2026-11-28 | Approved by Product Owner; OQ-T1 cap 160, OQ-T2 manual gallery row, OQ-T3 0.55 pw |
