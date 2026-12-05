---
id: FEAT-010
title: DPI metadata setting
status: Implemented
version: 1.0
updated: 2026-12-05
links: [ROADMAP, BRIEF, RESEARCH, FEAT-004, FEAT-005, FEAT-006, FEAT-011, FEAT-015, FEAT-016, FEAT-018, FEAT-019]
---

# FEAT-010 — DPI metadata setting

## 1. Overview
The user can ask for a DPI value (for example 200 or 300) and ExactSize writes it into the exported file as a label: JFIF density in a JPEG, one `pHYs` chunk in a PNG. DPI changes no pixels and no KB target; it is a header label only. The value comes from one optional field on the target step, which a preset with a DPI rule fills in. With the field empty, nothing is written, exactly as today. Release: MVP (R1 Phase B), Could, effort S (0.3 pw), RICE 5333 [Fact](docs/roadmap.md, FEAT-010 row). First in the cut order with the other Could items [Fact](docs/roadmap.md, release plan).

The engine already writes DPI: `CompressionRequest.dpi` reaches the JPEG and PNG encoders, and JPEG accepts 1–65535 [Fact](lib/features/compression/domain/compression_request.dart; lib/features/compression/data/turbo_jpeg_encoder.dart line 47; lib/features/compression/data/dart_png_encoder.dart line 26). Nothing sets it today, because `TargetSpec.request` never passes it [Fact](lib/features/target/domain/target_spec.dart lines 24-32). The work is the target field, the preset link, validation, strings and tests.

## 2. Problem statement
Some forms state a DPI (for example "200 DPI") next to the pixel size. Imresizer offers a DPI option [Fact](docs/research/competitors.md, Imresizer row), so users may expect it. Today ExactSize says "ExactSize does not set DPI" on specs that mention one [Fact](docs/features/FEAT-011-preset-library/prd.md, section 8).

**Unverified:** whether any portal reads the DPI label, rather than only checking pixels, KB and format, has no research source [Hypothesis]. A DPI rule in a circular is often a print-quality rule, and a label cannot satisfy that [Hypothesis]. This is why the feature stays Could and small (OQ-1).

## 3. Goals & success metrics
| Goal | Metric | Target |
|---|---|---|
| The label is written correctly | Test exports with DPI set whose read-back JFIF X/Y or `pHYs` rounds to the entered value | 100% |
| FEAT-018's promise holds | Allow-list tests (FEAT-018 FR-8) pass with DPI set | 100% |
| No change for users who ignore DPI | Output with the field empty is byte-identical to the build without this feature | 100% |
| Users do not misread DPI | Closed-test applicants asked if they thought DPI changes picture quality [Assumption: small sample, no analytics] | Reported to the Product Owner |
| The hypothesis gets tested | Real forms found whose portal checks the DPI label | At least 1 before R1, else the Product Owner decides to cut (OQ-1) |
| Small | Effort | 0.3 pw [Fact](docs/roadmap.md) |

No on-device usage counter for DPI: the value or its use could point to a form (FEAT-027 must not count it).

Non-goals: print size, mm/cm/inch input and DPI-to-pixel conversion (FEAT-005 OQ-2, not in the backlog); EXIF resolution tags or XMP; copying the source photo's DPI; resampling pixels to fit a DPI; any claim that the label satisfies a portal; saving DPI in custom presets (FEAT-012 decides).

## 4. User stories
- **US-1** As an applicant whose form asks for a DPI, I want to type it for my own target, so that the file carries that label.
  - **AC-1.1** Given I entered a valid target and DPI "300", when I export a JPEG, then its JFIF density is 300 dots per inch in both directions and the file has the same length as without DPI.
  - **AC-1.2** Given DPI "300" and format PNG, when I export, then the file has exactly one `pHYs` chunk of 21 bytes that reads back as 300 DPI.
  - **AC-1.3** Given DPI "0", "1201" or "300.5", when I tap Continue, then a message shows next to the field and I do not continue.
- **US-2** As an applicant who picks a form from the library, I want its DPI filled in for me, so that I do not read the circular for it.
  - **AC-2.1** Given a preset whose spec has DPI 200, when I apply it, then the DPI field shows 200 with the note that ExactSize adds it to the file.
  - **AC-2.2** Given that preset applied, when I clear the field and continue, then no DPI is written and the note is hidden.
  - **AC-2.3** Given a preset without DPI applied after one with DPI, then the field is empty.
- **US-3** As a user who does not care about DPI, I want nothing to change, so that my flow stays as fast.
  - **AC-3.1** Given the DPI field is empty, when I continue and export, then the JPEG keeps the default JFIF density (units 0, 1:1) and a PNG has no `pHYs` chunk, as today.
  - **AC-3.2** Given a fresh target step, then Continue is enabled with the DPI field empty.
- **US-4** As a privacy-minded user, I want DPI to be the only thing added, so that no location or device data sneaks in.
  - **AC-4.1** Given DPI set, when the allow-list tests of FEAT-018 run, then JPEG differs from the no-DPI file only in the JFIF density fields and the PNG only by the 21-byte `pHYs` chunk.
- **US-5** As a user, I want to know DPI is only a label, so that I do not expect sharper or larger pictures.
  - **AC-5.1** Given the DPI field is shown, then helper text says it is a label stored in the file and does not change the pixels.
  - **AC-5.2** Given any ExactSize screen or store text, then none says the label makes a portal accept the file.

## 5. User flows
**Main (manual).** 1. User fills width, height, KB and format (FEAT-005). 2. Optionally types DPI. 3. Continue validates all fields, DPI included (section 8). 4. Crop (FEAT-002), then compression (FEAT-004) encodes with DPI inside the size search. 5. Preview check (FEAT-006) shows its three rows; export (FEAT-007).

**Preset.** 1. User applies a preset (FEAT-011). 2. All target fields fill, DPI too (the spec's DPI, or empty). 3. User may edit or clear DPI. 4. Same as steps 3–5 above.

**Alternate.** Invalid DPI: message next to the field, no Continue. PNG pushed over the KB ceiling by the 21 bytes: FEAT-004's failure state (section 9). User switches format to JPEG (FEAT-015): DPI goes with the run.

## 6. Functional requirements
| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | The target step shall have one optional DPI field, empty by default. Continue shall work with it empty. | US-1, US-3 | Must |
| FR-2 | A DPI shall be a whole number from 1 to 1,200, parsed with the same whole-number rules as the KB fields (FEAT-005 section 8). An invalid value shall block Continue and never be dropped silently. | US-1 | Must |
| FR-3 | With the field empty, the system shall pass no DPI. The output shall be byte-identical to the output without this feature (JFIF keeps the encoder default, units 0 with a 1:1 aspect; no `pHYs`). | US-3 | Must |
| FR-4 | With a DPI, the JPEG shall carry JFIF density units 1 (inches) with X and Y equal to the DPI, and the PNG shall carry exactly one 21-byte `pHYs` chunk. No other route (no EXIF resolution tags, no XMP) [Fact](docs/features/FEAT-018-strip-metadata/prd.md, FR-8). | US-1, US-4 | Must |
| FR-5 | The DPI shall apply to both formats, to a FEAT-015 format-switched run, and to KB-only presets. It is part of the target value and travels with it. | US-1 | Must |
| FR-6 | The KB search and final size check shall include the DPI bytes, 0 for JPEG and 21 for PNG [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-14). The system shall never drop the DPI to reach the KB window; a miss uses FEAT-004's failure state. | US-1 | Must |
| FR-7 | Applying a preset shall set the DPI field to the spec's DPI, or empty it if the spec has none. The value is validated on Continue like a typed one, and the user may edit or clear it. | US-2 | Must |
| FR-8 | The preset DPI note shall change from "ExactSize does not set DPI." to the new text in section 8, in all 6 languages. It shows on the list row, and on the target step while the field still holds the form's DPI; it is hidden once the user edits or clears the field. The old sentence shall not remain in any language. | US-2, US-5 | Must |
| FR-9 | The DPI field shall show one line of helper text: a label in the file, no change to pixels. | US-5 | Must |
| FR-10 | The preview check shall keep its three rows. No DPI row (OQ-2). | US-3 | Should |
| FR-11 | The DPI value shall live in memory with the other target fields only. It shall not be stored, put in recents or logs, sent to crash reports, or counted. `TargetSpec.toString` stays redacted [Fact](lib/features/target/domain/target_spec.dart line 53). | US-4 | Must |
| FR-12 | No in-app text, store listing or docs shall claim the label satisfies a portal; the claims register (FEAT-016) shall list the rule. | US-5 | Must |
| FR-13 | The allow-list tests of FEAT-018 shall run with DPI set, and a round-trip test shall read the DPI back from a JPEG and a PNG. | US-4 | Must |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | No extra encode pass and no measurable time added; the DPI write adds 0 bytes to a JPEG and 21 to a PNG. |
| NFR-2 | Accessibility | The field has a visible label and a screen-reader label; the error and helper text are read with it; touch target at least 48 dp; works at 200% text size; the error does not rely on colour alone. |
| NFR-3 | Offline / poor network | Fully offline. No network call, no permission, no new package or native code [Fact](lib/features/compression/data/turbo_jpeg_encoder.dart; dart_png_encoder.dart). |
| NFR-4 | Localisation | Five new strings and one changed string (section 8) are in `app_en.arb` and the five other `app_*.arb` files (es, pt, hi, id, ar) through `/l10n-translate` [Fact](CLAUDE.md, Localization). Status is `AI-reviewed only`. "DPI" stays untranslated. Numbers are formatted by locale inside bidi isolates; Arabic uses digits 0-9. Keep placeholder names and ICU syntax. No language ships the old note sentence [Fact](lib/l10n/app_localizations_*.dart, `presetNoteDpi`: en, es, pt, hi, id, ar all say ExactSize does not set DPI). |
| NFR-5 | Determinism | Same pixels, target and DPI give byte-identical output on a device [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-15). |
| NFR-6 | Testing | Unit tests for the validation rows; engine tests for FR-3, FR-4, FR-5, FR-6 and FR-13; a widget test that a preset fills and clears the field. |

## 8. Validation rules
| Field / input | Rule | Error message |
|---|---|---|
| DPI | Optional; empty means none | none |
| DPI | Whole digits, 1 to 1,200; 0, negative, 1,201 and digit strings over 9 digits fail | "Enter a DPI between {min} and {max}." |
| DPI | Not whole (any separator: "300.5", "300,5", "1,000", "1.000") | "Use a whole number for DPI." |
| Preset DPI | Whole 1–1,200, checked when the library loads [Fact](docs/features/FEAT-011-preset-library/prd.md, section 8) | existing library error, unchanged |

New and changed strings (English; the other five go through `/l10n-translate`):
| Use | Text |
|---|---|
| Field label | "DPI (optional)" |
| Helper | "A label stored in the file. It does not change the pixels." |
| Range error | "Enter a DPI between {min} and {max}." |
| Whole-number error | "Use a whole number for DPI." |
| Preset note, changed | "This form also asks for {dpi} DPI. ExactSize adds it to the file." |

The fifth new string is the screen-reader label for the field, "DPI, optional" [Assumption: may merge with the visible label].

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| DPI 1 and 1,200 | Accepted. 0 and 1,201 give the range message. |
| Paste of 20 digits | Range message, no overflow (as FEAT-005). |
| JPEG with DPI | Same length as without; the quality search lands on the same quality [Hypothesis: confirm in the test, FR-6]. |
| PNG at the KB ceiling, the 21 bytes tip it over | FEAT-004 failure state with closest size; DPI is not dropped; user can clear the field and retry. Rare. |
| PNG `pHYs` stores pixels per metre, so 300 DPI reads back as about 299.9994 | Round-trip error is at most about 0.013 DPI, rounds to the entered value [Hypothesis: verify with the pinned `image` 4.13.1]. |
| Preset has DPI, user clears or edits it | The user's value wins; the note is hidden. |
| User types DPI, then applies a preset without DPI | Field is emptied, like every other field the preset sets. |
| Form states size in cm or mm at a DPI | Not converted; the user enters pixels (FEAT-005 OQ-2). |
| Source photo carries its own DPI or EXIF resolution | Never carried over; output is encoded from pixels (FEAT-018). |
| App that re-compresses a shared file (for example a messenger) | May strip the label; ExactSize cannot prevent it [Hypothesis]. |
| User expects DPI to enlarge or sharpen | Helper text (FR-9); no quality change. |
| Device rotation or app recreation | Field keeps its value for the session, like the other fields. |
| Portal wants DPI but no preset lists it | User types it; ExactSize never infers it. |

## 10. Compliance & data privacy
- **Money / PCI-DSS:** N/A. No money, card, wallet or credential exists in the field, data or UI. PCI-DSS scope is not engaged [Assumption](docs/product/vision.md, compliance scope). Examples here use synthetic values; any future card example must use `[PLACEHOLDER]`.
- **Bangladesh Bank:** N/A for this feature. Nothing moves or authorises money [Hypothesis](docs/research/competitors.md, market notes).
- **Personal data:** none. DPI is a number the user picks or a public form fact, and it is not linked to a person [Assumption]. It is held in memory for the session only (FR-11), with no consent, retention or logging.
- **Privacy risks flagged:** (1) FEAT-018's promise, "nothing but DPI is added", must hold: allow-list tests with DPI set (FR-13); no EXIF resolution tags, XMP, software or device fields. (2) An unusual DPI in a shared file, or a preset's DPI in a log, could hint at the form someone applied to [Hypothesis]; hence no logs, crash detail or counters (FR-11), and no preset ids with it (FEAT-011 section 10).
- **No network, no permission, no new dependency** (NFR-3); Play Data Safety and store label answers do not change. FEAT-016's register gains only the FR-12 wording rule.
- **Liability flag:** a DPI label is not proof of print resolution. Copy must not suggest it is; wording belongs to the Product Owner and counsel [PLACEHOLDER: terms and privacy policy URL].

## 11. Dependencies
- **FEAT-004:** engine and size gate (FR-14); no change needed. **FEAT-005:** the target model gains an optional `dpi` field, and the target step gains the field; a minor change to its PRD (section 8). **FEAT-011:** FR-14, the section 8 note and the "Spec has a DPI rule" row change (FR-8); the data keeps its `dpi` entries, so the 15–20 specs need no edit (OQ-6). **FEAT-006:** none under OQ-2(a). **FEAT-015:** format switch must carry DPI (`TargetSpec.withFormat`). **FEAT-018:** allow-list tests with DPI (FR-13). **FEAT-019:** six-language strings. **FEAT-016:** claims register. **FEAT-009, FEAT-012:** per-spec DPI rides with the target; saving it is FEAT-012's decision (OQ-7).
- **UI work:** a new field on a real screen. Per the workspace rule, tell the Product Owner before designing; the screen goes through impeccable in its lean mode.
- Edits to the Approved or Implemented PRDs above need a version bump and a change-log line when this PRD is approved.

## 12. Open questions
- [x] **OQ-1 Do real portals check the DPI label?** Decided 2026-12-05 (Product Owner): (a), build as cheap parity, last in Phase B, first to cut, no claims. Still unverified [Hypothesis]; record circulars that name a DPI while sourcing specs. Only evidence: Imresizer offers DPI; no portal is known to reject on it [Hypothesis]. At Confidence 50% instead of 80%, RICE would be 3333, not 5333. Options: (a) build as cheap parity, last in Phase B, first to cut, with no claims (recommended); (b) hold until closed-test applicants or the circulars behind FEAT-011 show one such portal; (c) reject. While sourcing FEAT-011 specs, record which circulars name a DPI.
- [x] **OQ-2 DPI row on the check screen.** Decided 2026-12-05: (a), no row. (a) None, keep three rows (recommended: the row would only confirm a label we wrote, and costs strings in 6 languages and RTL); (b) a fourth row only when DPI is set, read back from the final bytes (FEAT-006 changes).
- [x] **OQ-3 Source of DPI.** Decided 2026-12-05: (C), both. (A) Preset only: no new field, but manual-target users cannot set it. (B) Manual field only: presets keep the note and the user types it. (C) Both: one optional field the preset fills (recommended; one model, one validation path).
- [x] **OQ-4 Field layout.** Decided 2026-12-05: collapsed under "more options", opened when a preset fills it or an error shows; details in the design pass. Always visible, or collapsed under "more options" and opened when a preset fills it or an error shows (recommended, keeps the common screen unchanged). Decided in the design pass.
- [x] **OQ-5 Range.** Decided 2026-12-05: 1–1,200. 1–1,200 as FEAT-011 uses; the engine allows up to 65,535. Is any form known above 1,200 [Assumption: none]?
- [ ] **OQ-6 Preset data (tech plan).** Keep the `notCovered.dpi` entries and read them as the form's DPI (no data edit; name is now misleading), or add a `dpi` field and migrate the specs.
- [ ] **OQ-7 Saved custom presets (FEAT-012).** Does a custom preset store DPI? Decide in FEAT-012's PRD.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft |
| 1.0 | 2026-12-05 | Approved. OQ-1 to OQ-5 decided (Product Owner took the recommended options); OQ-6 left to the tech plan, OQ-7 to FEAT-012. |
| 1.0 | 2026-12-05 | Implemented (/approve FEAT-010 implemented): tasks T01–T09 done, CI run 47546376570 green |
