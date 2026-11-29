---
id: FEAT-018
title: Strip location and EXIF metadata on export
status: Implemented
version: 1.0
updated: 2026-11-30
links: [ROADMAP, BRIEF, RESEARCH, FEAT-001, FEAT-002, FEAT-004, FEAT-007, FEAT-010, FEAT-016, FEAT-019, ADR-002]
---

# FEAT-018 — Strip location and EXIF metadata on export

## 1. Overview
ExactSize writes every exported photo or signature from bare pixels, so the file should carry no location, camera or time-taken details from the original. Reading the code says this is already true, so nothing needs "stripping". The work is to (a) prove it at byte level for JPEG and PNG, (b) add a guard so that later features cannot add metadata (FEAT-010 DPI must be the only addition), and (c) settle what the app may say about it, inside FEAT-016's claims rules. No new screen and no new code on the export path.

Release: MVP, Phase A (last Phase A item, ROADMAP Milestones). Roadmap rating: Should, 0.3 pw. The row title keeps the word "Strip" because IDs and titles are the Product Owner's to change; this PRD calls the mechanism "never copied".

## 2. Problem statement
Camera and gallery photos can hold GPS position, phone make and model, serial numbers, owner name, capture time, and a small embedded preview of the uncropped original. Forms are uploaded to portals the user does not control, and students include minors. If any of that reached the exported file it would leave with the upload. The wording "photos never leave the phone" (FEAT-016) does not cover what the exported file itself carries.

**What is known (source-level facts, not yet byte-level proof)**

| # | Statement | Tag |
|---|---|---|
| 1 | The output is encoded from pixels, never from the original file bytes | [Fact](docs/features/FEAT-004-kb-range-compression/prd.md FR-2; lib/features/compression/data/turbo_jpeg_encoder.dart; lib/features/compression/data/dart_png_encoder.dart) |
| 2 | The JPEG wrapper sets only quality, subsampling, Huffman optimisation, baseline mode, no arithmetic coding, and density when DPI is given. It never sets an ICC profile or writes a marker | [Fact](packages/es_codec/lib/src/turbojpeg_encode.dart) |
| 3 | In the vendored libjpeg-turbo 3.2.1 the ICC marker is written only after `tj3SetICCProfile` is called, and the JFIF header says "No thumbnail image" | [Fact](packages/es_codec/third_party/libjpeg-turbo/src/turbojpeg.c line 1410; jcmarker.c line 384) |
| 4 | PNG: the pinned `image` 4.13.1 writes `iCCP`, `cICP` and `tEXt` only when the image or encoder has them set, and `pHYs` only when pixel dimensions are set. The app sets only `pHYs`, and only with DPI | [Fact](lib/features/compression/data/dart_png_encoder.dart; image-4.13.1 lib/src/formats/png_encoder.dart lines 47-85) |
| 5 | The only extra bytes FEAT-004 may add are JPEG comment (COM) padding, payload fixed at 0x20 | [Fact](lib/features/compression/domain/jpeg_padder.dart; FEAT-004 prd FR-8, FR-14) |
| 6 | DPI is plumbed (`CompressionRequest.dpi`) but never set today, so no density and no `pHYs` is written | [Fact](lib/features/target/domain/target_spec.dart line 23) |
| 7 | EXIF orientation is applied to the pixels and no orientation value is passed on. The probe reads orientation only | [Fact](docs/features/FEAT-002-crop-resize/prd.md FR-3, AC-3.5; lib/features/crop/data/source_probe.dart) |
| 8 | Picked images are not copied, and the manifest bans `ACCESS_MEDIA_LOCATION` | [Fact](docs/features/FEAT-001-pick-image/prd.md FR-8, FR-18; android/app/build.gradle.kts line 103) |
| 9 | The exported name follows `exactsize-<W>x<H>-<TOKEN>.<ext>` and is implemented | [Fact](lib/features/export/domain/export_name.dart line 8; FEAT-007 prd FR-4) |
| 10 | No code in `lib/` or `android/app/src` calls a metadata writer (`ExifInterface.setAttribute`, `saveAttributes`, `tj3SetICCProfile`, `iccProfile`, `textData`). The generated JNIgen bindings do expose `setAttribute` and `saveAttributes`, so a later change could call them | [Fact](repo search 2026-11-28; packages/es_codec/lib/src/android/android_graphics.g.dart) |
| 11 | Existing tests are partial. PNG: no `iCCP`, `eXIf`, `tEXt`, `zTXt`, `iTXt`, and `pHYs` is 21 bytes. Golden outputs: no APP1 and no `eXIf`. Not covered: other JPEG markers (APP2, APP13, APP14, other COM), bytes after EOI, the JFIF thumbnail size, other PNG chunks (`tIME`, `sRGB`, `gAMA`, `iDOT`), canary strings, and seeded sources through the real decode path | [Fact](test/features/compression/png_path_test.dart line 74; test/features/preview/data/file_output_measurer_test.dart line 107) |
| 12 | `docs/research/` has no finding on metadata or EXIF. RESEARCH gap 2 covers on-device privacy and honest store disclosures only | [Fact](docs/research/competitors.md gap 2; search of docs/research, no hits) |

**Assumptions and hypotheses**
- The platform decoders put only pixels into the hand-over buffer. By design (FEAT-002 hand-off carries no EXIF, GPS, name or path) but not yet proven by a seeded test. [Assumption]
- Users and store reviewers value the guarantee. No research supports it; the ROADMAP confidence of 50% stands. [Hypothesis]
- Some portal or human reviewer may rely on the EXIF capture time. RESEARCH A1 says circulars ask for photos "taken within three months" [Fact](docs/research/competitors.md, A1), but nothing shows a portal reading EXIF. [Hypothesis]
- An embedded EXIF preview can show the uncropped original after a crop. General format knowledge, not in `docs/research/`. [Hypothesis]
- Android may redact GPS in gallery URIs for apps without `ACCESS_MEDIA_LOCATION`. [Hypothesis](FEAT-001 prd section 9). It does not change the output.

## 3. Goals & success metrics
| Goal | Metric | Target |
|---|---|---|
| Output holds nothing but the allowed structure | Exported files with a disallowed JPEG marker, PNG chunk, thumbnail or bytes after the end of the image, across the fixture matrix and each release candidate | 0 |
| No personal value survives | Canary strings from seeded sources found in exported bytes or in logs | 0 |
| Every input source is covered | Source types in section 4 run through the real decode, crop and compress path, to JPEG and to PNG | 100% of listed (HEIC only where the device decodes it) |
| DPI stays the only addition | Extra bytes when DPI is set (FEAT-010) | JPEG 0 bytes (JFIF density fields only); PNG exactly 21 bytes (`pHYs`) |
| No overclaiming | User-facing metadata sentences without a register ID and a passing test | 0 |

**Non-goals:** cleaning the user's originals or any file outside the app; a viewer that shows what metadata an original had (it would have to read GPS); a "keep metadata" switch (OQ-3); a post-encode strip pass (FEAT-007 FR-3 and FEAT-004 FR-14 forbid editing the file afterwards); anonymising pixels (faces, text in the background); system records outside the file such as gallery "date added"; what receiving apps or portals do with the file; changing the colour policy (decided, FEAT-004 OQ-6); batch (FEAT-022); customer-named files (FEAT-023).

## 4. User stories
- **US-1** As an applicant, I want the file ExactSize exports to carry no location, camera or time-taken details from my original, so that my home, phone and habits are not exposed by the portal, the receiving app or anyone who gets the file.
  - **AC-1.1** Given a camera-style JPEG whose EXIF holds GPS [GPS-PLACEHOLDER], make, model, serial, owner and capture time, plus XMP, IPTC, a maker note, a thumbnail and an ICC profile (synthetic fixture, unique canary text in each field), when I crop, compress and export it as JPEG, then the file passes the FR-1 allow-list and contains no canary (FR-3).
  - **AC-1.2** Given the same fixture and a PNG target, when I export, then the file passes the FR-2 allow-list and contains no canary.
  - **AC-1.3** Given that photo chosen from the gallery, then given the same photo arriving by share-in, when each is exported, then both outputs pass AC-1.1 (FR-6).
  - **AC-1.4** Given a result I saved and the same result shared, when I check the saved item and the file the receiving app reads, then both pass FR-1 or FR-2 (FEAT-007 FR-3: bytes unchanged).
- **US-2** As an applicant with an unusual file, I want the same result from HEIF, PNG with text chunks and photos with no metadata, so that I never need to know what my file contained.
  - **AC-2.1** Given a HEIC with Exif and XMP items on a device that decodes it, when I export, then the output passes FR-1 or FR-2 and is upright.
  - **AC-2.2** Given a PNG with `tEXt`, `zTXt`, `iTXt`, `eXIf`, `iCCP` and `tIME` chunks, when I export it as JPEG or as PNG, then the output passes and holds no canary.
  - **AC-2.3** Given a photo with no EXIF at all, when I export, then export succeeds, the output passes, and no metadata message, warning or error is shown.
  - **AC-2.4** Given a JPEG with extra bytes after its end marker (stand-in for a motion-photo video), when I export, then the output ends at the end marker and holds none of those bytes.
- **US-3** As an applicant, I want my photo to come out upright with no rotation tag, so that the portal shows it correctly and nothing is left in a tag.
  - **AC-3.1** Given fixtures with EXIF orientation 1 to 8, when exported, then each output decodes upright and has no orientation tag (FR-5).
  - **AC-3.2** Given a missing or invalid orientation value, when exported, then it is treated as 1 (FEAT-002 AC-3.3), no error appears and the output passes.
- **US-4** As an applicant, I want the exported file name to reveal nothing about my original, so that the receiving app and the portal learn nothing from it.
  - **AC-4.1** Given a source named `[SOURCE-NAME-PLACEHOLDER]` with a date in its name (synthetic), when I save and when I share, then the saved name and the shared display name match the FEAT-007 FR-4 pattern, and those two names and the temp file name contain no part of the source name and no date or time (FR-9).
- **US-5** As the maintainer, I want a failing check when anything other than DPI is added to an export, so that the promise cannot erode silently.
  - **AC-5.1** Given DPI set to 200 or 300 on the encoders, when JPEG and PNG are produced, then the JPEG differs from the no-DPI output only in the JFIF density fields (same length), the PNG differs only by one 21-byte `pHYs` chunk, and both pass FR-1 and FR-2 (FR-8).
  - **AC-5.2** Given a change that calls a metadata writer, sets `iccProfile`, `textData` or an exif field on an `image` object, or adds a package from the metadata-writer list, when tests run, then they fail and the message points to this PRD and to FEAT-016 FR-12 (FR-7).
  - **AC-5.3** Given a change that writes a COM segment whose payload is not 0x20, or any extra marker or chunk, when tests run, then they fail.
  - **AC-5.4** Given a check run that finds no fixtures, no outputs or an unparseable file, when it finishes, then it fails and does not pass (NFR-8).
- **US-6** As the Product Owner, I want any "metadata" wording tied to a passing test and a register ID, so that the app and the store listing never overclaim.
  - **AC-6.1** Given the claims register, when this feature ships, then it holds a claim for the sentence in FR-11 with check type "code test" naming the FR-1 to FR-6 tests, and the Location row note is updated.
  - **AC-6.2** Given the app strings, when I read them in all six languages, then none says or implies "no metadata", "anonymous", "untraceable" or that the original in the gallery was changed.
  - **AC-6.3** Given a release candidate, when the FR-12 command runs on a file exported by the release build and pulled with `adb`, then it passes.
  - **AC-6.4** Given logs and crash reports from the matrix run, when searched for canaries, then none is found (FR-10).

## 5. User flows
**Main flow (no user step is added).**
1. Pick (FEAT-001): a read-only URI, no copy, no metadata read.
2. Crop (FEAT-002): reads the orientation value only, decodes to 8-bit sRGB pixels and hands over pixels with no metadata.
3. Compress (FEAT-004): encodes from pixels. Writes the JFIF header (plus density after FEAT-010) or `pHYs`, and COM padding only if the KB floor needs it.
4. Export (FEAT-007): writes those bytes unchanged under the fixed name.

Metadata could enter at three points: source decode (pixels only), the encoder (writer allow-list, FR-1, FR-2, FR-7) and export (bytes unchanged, fixed name). FEAT-010 is the one planned addition (FR-8).

**Alternate flows.** No-EXIF source: same flow, no message. Corrupt or unreadable EXIF: orientation falls back to 1 and the flow continues (FEAT-002 AC-3.3).

**Error flow.** None for the user. Maintainer flow: a failed check blocks the change; a deliberate new metadata field needs a PRD change and the FEAT-016 change procedure first.

## 6. Functional requirements
Priorities are inside this feature; the roadmap rates the feature itself Should.

| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | Every exported JPEG shall contain only these segments before the scan: SOI, APP0 JFIF (length 16, thumbnail 0×0), optional COM segments whose payload is only 0x20 bytes, DQT, SOF0, DHT, SOS. It shall end at EOI with no bytes after it. Any other marker (APP1 to APP15, other COM content, DRI) fails the check. | US-1, US-2 | Must |
| FR-2 | Every exported PNG shall contain only the chunks IHDR, optional `pHYs`, IDAT and IEND, in that order. Any other chunk type fails the check, including `tEXt`, `zTXt`, `iTXt`, `eXIf`, `iCCP`, `sRGB`, `gAMA`, `cHRM`, `cICP`, `tIME`, `bKGD` and `iDOT`. | US-1, US-2 | Must |
| FR-3 | Seeded sources shall carry a unique canary string in each metadata field (GPS, make, model, serial, owner, capture time, XMP, IPTC, maker note, PNG text). The exported bytes shall contain none of them. The bytes before the scan (JPEG) or in any chunk other than IDAT (PNG) shall also contain none of the signatures `Exif`, `http://ns.adobe.com/`, `Photoshop 3.0`, `8BIM`, `ICC_PROFILE`, `MPF`. The signature scan skips compressed pixel data, which could match by chance. | US-1, US-2 | Must |
| FR-4 | The system shall write no colour profile or colour-space marker or chunk (ICC, `sRGB`, `gAMA`, `cHRM`, `cICP`). Output is untagged sRGB [Fact](FEAT-004 prd OQ-6, decided 2026-11-20). This feature shall not change pixel values or the colour conversion owned by FEAT-002 FR-10. | US-1 | Must |
| FR-5 | Orientation shall be applied to the pixels and no orientation tag shall remain. For source orientation values 1 to 8, the output shall decode upright and pass FR-1 or FR-2. | US-3 | Must |
| FR-6 | The proof shall run through the real decode, crop and compress path for these sources, each to JPEG output and to PNG output: camera-style JPEG (the camera file route), gallery JPEG, share-in JPEG, JPEG with no EXIF, JPEG with bytes after EOI, PNG with text chunks, and HEIC where the device decodes it. | US-1, US-2 | Must |
| FR-7 | An automated source check shall fail when code under `lib/`, `android/app/src` or `packages/es_codec/lib` (generated bindings excluded) calls a metadata writer: `ExifInterface.setAttribute` or `saveAttributes`, `tj3SetICCProfile`, or sets `iccProfile`, `textData` or exif on an `image` object; or when `pubspec.yaml` adds a package on a reviewed metadata-writer list. The message shall point to this PRD and FEAT-016 FR-12. | US-5 | Must |
| FR-8 | When DPI is set (FEAT-010), the JPEG shall differ from the no-DPI output only in the JFIF density fields (units 1, X and Y equal to the DPI, same length), and the PNG shall add exactly one `pHYs` chunk of 21 bytes. DPI shall not be written by any other route (no EXIF resolution tags, no XMP). The same allow-list tests shall run with DPI set. | US-5 | Must |
| FR-9 | The saved name and the shared display name shall match `ExportName.pattern`. Those two names and the temp file name shall contain no part of the source name and no date or time. This adds a test only; the rule is FEAT-007 FR-4 and FR-5. | US-4 | Must |
| FR-10 | This feature shall read, parse and store no metadata value from any source (orientation excepted, FEAT-002 FR-3). Logs and crash reports shall hold only enum codes; the matrix run shall find no canary in them. | US-6 | Must |
| FR-11 | The app may state: "The file ExactSize saves does not carry your original photo's location, camera model or time taken." (draft, 17 words, OQ-1). It shall name the saved file only, shall appear only while the FR-1 to FR-6 tests pass for the release candidate, and shall be a register claim with check type "code test". | US-6 | Should |
| FR-12 | One repeatable command shall check any single file against FR-1 to FR-4 and print only pass or fail with the marker or chunk name and offset (no values), so the release checklist can run it on a file pulled from a real build. | US-6 | Should |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | No runtime cost. No code is added to or changed on the export path, so export time and output bytes stay as they are. The allow-list tests run on the dev host in under 10 s [Assumption]. |
| NFR-2 | Determinism | Two encodes of the same pixels and settings are byte-identical (FEAT-004 FR-15), which shows no timestamp or device value sits in the file. The matrix asserts it. |
| NFR-3 | Offline / poor network | Nothing uses the network: no geocoding, no lookup, and the FR-12 command works offline. |
| NFR-4 | Localisation | The FR-11 sentence is one plain sentence with no placeholders and no format names. It goes through `/l10n-translate` (FEAT-019), status "AI-reviewed only". The residual translation error risk is a [Hypothesis]. |
| NFR-5 | Accessibility | Text in the existing privacy explainer only, no new screen or icon-only meaning. It is readable by a screen reader and at 200% font. |
| NFR-6 | Test-asset privacy | Fixtures are synthetic. Canary strings and `[PLACEHOLDER]` values only: no real photo, coordinates, name or serial in the repo. |
| NFR-7 | Traceability | Each FR maps to a named test, and the claims register lists those tests. |
| NFR-8 | Fail closed | The checks fail on zero fixtures, zero outputs, or a file the parser cannot read. A parser error is a failure. |
| NFR-9 | Compatibility | JPEG and PNG byte checks run on the API 28 and latest-API emulators (Phase A exit set-up). HEIC rows run only where the device decodes HEIC. |

## 8. Validation rules
No user input and no new user-facing message. These rules apply to files and wording, and their messages are test failures.

| Field / input | Rule | Error message (test output only) |
|---|---|---|
| Exported JPEG | FR-1 allow-list | "Unexpected JPEG marker 0x[XX] at offset [N]. See FEAT-018 FR-1." |
| Exported PNG | FR-2 allow-list | "Unexpected PNG chunk [TYPE] at offset [N]. See FEAT-018 FR-2." |
| Any exported file | FR-3 canaries and signatures absent | "Metadata signature or canary [ID] found. See FEAT-018 FR-3." |
| Source tree and `pubspec.yaml` | FR-7 | "Metadata writer [NAME] found at [FILE]. Follow FEAT-016 FR-12 and FEAT-018." |
| App strings | FR-11 wording rules (AC-6.2) | "String [KEY] makes a metadata claim without a register ID." |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Camera photo with GPS on | Output has no GPS. The camera file in app-private cache still holds GPS until `release()` or the next start; deletion is claim C4 (FEAT-001), outside this feature. |
| Gallery photo where Android hides GPS | No difference to the output. |
| HEIF with Exif and XMP items | Built from pixels; `irot`/`imir` applied by FEAT-002 (lib/features/crop/data/heif_orientation.dart). HEIC the device cannot decode is refused earlier (`UNSUPPORTED_INPUT`). |
| PNG with `tEXt`, `zTXt`, `iTXt`, `eXIf`, `tIME`, `iCCP` | None carried. Output allow-list holds. |
| Source with no EXIF | Same output structure. No message, no error. |
| JPEG with an embedded preview of the uncropped original | The output has no APP1 and a JFIF thumbnail of 0×0, so the original cannot reappear. [Hypothesis: risk class from general format knowledge.] |
| Bytes after EOI (motion-photo video, multi-picture or gain-map data) | The decoder reads the primary image. The output ends at EOI (FR-1). Real vendor motion photos are not committed; a synthetic stand-in is used. |
| CMYK, 16-bit, wide-gamut or ICC-tagged source | FEAT-002 converts to 8-bit sRGB; no profile is written (FR-4). A slight colour shift on saturated colours is possible if the platform decoder does not convert [Hypothesis]; it is a FEAT-002 question. |
| Malformed or oversized EXIF in a source | Orientation falls back to 1 (FEAT-002 AC-3.3). The platform exception text is dropped, not logged (it can contain a URI). |
| COM padding added by FEAT-004 | Allowed only with 0x20 payload (FR-1). The check never removes it, so the size gate is unaffected (FEAT-004 FR-14). |
| DPI set later (FEAT-010) | Only density or `pHYs` is added (FR-8). |
| File-system times and gallery "date added" | They record export time, not capture time, and are not in the file bytes. Out of scope; FEAT-007 prd section 9 notes it. The gallery may show today's date for the saved file, because the file holds no capture time [Hypothesis, not verified on a device]. The FR-11 wording avoids "no date". |
| A saved ExactSize file is picked again as a source | It is a normal source and passes the same path. |
| Pixels show a face, a signature, a house number or a card | Pixels are not changed or inspected. The file is opaque bytes, as in FEAT-007 section 10. FR-11 never says "anonymous". |

## 10. Compliance & data privacy
- **Money / payments involved? PCI-DSS scope?** N/A — this feature changes which metadata an image file holds. It handles no card number, token, merchant credential or payment flow, and no money moves. A user may choose a photo that shows a payment card; the file is opaque bytes (no detection, no logging, nothing sent by ExactSize), the same position as FEAT-007 section 10 [Assumption: legal reading open, FEAT-007 OQ-10]. In-app purchases are Google Play Billing (FEAT-026), outside this feature.
- **Bangladesh Bank requirements that apply:** N/A — no payment instrument, wallet, PSP/PSO service or money movement, and no financial data, so no Bangladesh Bank payment rule is engaged. Consistent with the brief [Assumption](docs/product/vision.md) and the research note [Hypothesis](docs/research/competitors.md Market notes). Revisit if an operator or partner edition sends identity or KYC photos to a server: Bangladesh Bank identity-verification rules and national data-protection rules would then need a fresh review [Assumption, not researched].
- **Personal data in metadata (the reason for this feature).**

  | Field | Why it is personal data |
  |---|---|
  | GPS position and altitude | Can reveal a home, school or workplace |
  | Device make, model, body and lens serial | Identifies the phone and links files from it |
  | Owner, artist, copyright, XMP creator | A name |
  | Capture date, time and time zone offset | Habits and when the user was where; PNG `tIME` likewise |
  | Maker note, IPTC, XMP edit history, face regions, unique image ID | Vendor data that may hold serials, names or positions |
  | Embedded thumbnail or preview | Pixels of the original, possibly the cropped-out part |

  These are standard EXIF, XMP and PNG fields [Hypothesis: format knowledge, not in `docs/research/`]. ExactSize never reads them (FR-10). It does not collect them, so there is no purpose, retention or consent to record beyond that. Students include minors; nothing changes for children's privacy.
- **Store data-safety label.** No change. The app reads no location (FEAT-002 FR-3) and the manifest bans `ACCESS_MEDIA_LOCATION`, so the Location row stays "Not touched" [Fact](docs/features/FEAT-016-on-device-privacy/claims.md section 2). The claims register says "No 'location removed' claim until FEAT-018 is verified"; that condition is met only when FR-1 to FR-6 pass. Cross-flag for FEAT-025: an ad SDK may collect location data, so the FR-11 sentence, which is about the saved file, must never be generalised to "ExactSize never touches your location" in a build with ads [Hypothesis, FEAT-016 claims columns]. Apple labels apply only if iOS ships.
- **No logging of metadata values.** Release and debug logs, crash reports and test output hold only enum codes, check names, marker or chunk names and offsets. Never a GPS value, make, model, serial, owner, capture time or canary text (FR-10; FEAT-002 FR-24; FEAT-016 enum-only wrappers).
- **Privacy risks to flag.**
  - Overclaiming. Stripping metadata does not anonymise a photo; pixels still show faces and text.
  - The original in the gallery keeps its metadata, and Save and Share send the new file, which is a copy outside ExactSize's control (claim C8).
  - Test fixtures must stay synthetic (NFR-6).
  - The camera source file holds GPS in app-private cache until released (section 9).
  - A user who needs the capture time for a portal loses it (OQ-3).
- Sensitive values in examples use `[PLACEHOLDER]`.

## 11. Dependencies
- **FEAT-004** (encoders, FR-2, FR-8 padding, FR-14 size gate, OQ-6 no ICC); **FEAT-002** (orientation FR-3, colour FR-10); **FEAT-001** (sources, no copy, no location permission); **FEAT-007** (bytes unchanged FR-3, name FR-4 and FR-5).
- **FEAT-016:** claims register (new claim plus the Location row note), explainer text, change procedure FR-12, the existing whole-tree scan and reviewed lists. Whether the FR-7 check extends that scan or is its own test is a Stage 6 decision.
- **FEAT-010** (Could, Phase B) follows this feature and inherits FR-8. The roadmap dependency is soft: re-encoding already strips by default.
- **FEAT-019:** one new sentence in six languages. **FEAT-023** (Later) would let users name files and brings its own privacy flag. **FEAT-025:** SDK data and the label (above). **ADR-002:** the pinned codecs; a version bump of `image` or libjpeg-turbo must re-run the checks.
- No legal or content input is needed except the Product Owner's wording decision (OQ-1).
- **Effort note.** The roadmap says 0.3 pw. This PRD estimates 0.4 pw [Assumption], 0.1 pw more:
  - allow-list parsers for JPEG and PNG plus the FR-12 command, 0.5 d;
  - synthetic seeded fixtures, 0.5 d;
  - the real-pipeline matrix on emulators (sources by two outputs, orientation 1 to 8, DPI on), 0.5 d;
  - the FR-7 source check, 0.25 d;
  - register claim, explainer sentence, translation hand-off and release checklist line, 0.25 d.

  RICE with 0.4 pw: 10000 × 0.5 × 50% ÷ 0.4 = 6250, against 8333 at 0.3 pw. R1 would grow from 25.8 to 25.9 pw. To hold 0.3 pw: defer FR-11 and FR-12 to the next FEAT-016 claims change (about 0.1 pw saved). The roadmap is not edited here.

## 12. Open questions
None blocks approval of the proof and the guard.
- [ ] **OQ-1 Wording (needed before the string is written).** Add the FR-11 sentence? **Recommended default:** yes, in the privacy explainer and the register only; not on the result screen, and not in the store listing until the release checklist run passes. Draft text: "The file ExactSize saves does not carry your original photo's location, camera model or time taken."
- [ ] **OQ-2 Colour profile.** Dropping the ICC profile was decided on 2026-11-20 (FEAT-004 OQ-6). **Recommended default:** adopt it unchanged; reopen only if a portal is found to reject untagged files [Hypothesis: none known].
- [ ] **OQ-3 Keep-metadata option.** Some portals might want a capture time. **Recommended default:** no option in R1; always strip. Revisit with real feedback.
- [ ] **OQ-4 Runtime self-check.** Should every export be checked against the allow-list in the app and refused on a mismatch? **Recommended default:** no; tests, the source check and the FR-12 command only, so no new code runs on the export path.
- [ ] **OQ-5 Effort.** 0.3 pw (roadmap) or 0.4 pw (this PRD)? **Recommended default:** 0.4 pw. Alternative: 0.3 pw by deferring FR-11 and FR-12.
- [ ] **OQ-6 HEIC coverage.** HEIC rows run only where a device decodes HEIC. **Recommended default:** accept "not run on devices that cannot decode it" as a residual risk, since output is built from pixels.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-28 | First draft |
| 1.0 | 2026-11-28 | Approved by Product Owner; open-question defaults stand |
