---
id: FEAT-020
title: Signature cleanup and auto-crop (FEAT-020, FEAT-021)
status: Approved
version: 1.1
updated: 2026-12-06
links: [ROADMAP, FEAT-021, FEAT-002, FEAT-004, FEAT-006, FEAT-008, FEAT-011, FEAT-016, FEAT-019]
---

# FEAT-020 and FEAT-021 — Signature cleanup and auto-crop

## 1. Overview
One document, two roadmap IDs kept distinct (Product Owner, 2026-12-05). **FEAT-020** turns a phone photo of a signature into a clean upload: flatten shadows, push the paper to white, darken the ink, keep strokes as drawn. **FEAT-021** finds the ink and sets the crop frame around it, at the target shape, as a starting frame the user can adjust. Both run on the phone with plain image processing: no AI, no network. They share one ink-versus-paper step, so FEAT-021 can ship first. Every requirement and story is tagged 020, 021, or "020, 021" when it serves both.

**Release:** MVP, R1 Phase B. FEAT-020: Should, M, roadmap effort 1.5 pw, RICE 4267. FEAT-021: Could, S, 0.5 pw, RICE 2400 [Fact](docs/roadmap.md). Priorities in section 6 are within each feature.

## 2. Problem statement
Signature uploads fail or look poor: photos show shadows, grey or yellow paper, faint ink, and a lot of empty space around the name; targets are small strips such as 300×80 px [Fact](https://tool.teamzlab.com/bd/photo-signature-resizer/) or 140×60 [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, AC-2.2). Among the tools reviewed, only the Bangladesh web tool offers signature clean-up (whiten paper, darken ink) with a preview, and no native app does both cleanup and exact size [Fact](docs/research/competitors.md, Gap 3 and the capability matrix, "Signature tools" row). Apps not profiled (one claims a "signature maker") may also do it: unknown [Hypothesis]. How many users need cleanup or lose time framing is unknown [Assumption]. Today the user frames a signature by hand with the FEAT-002 crop frame, which starts as a centred area [Fact](docs/features/FEAT-002-crop-resize/prd.md, AC-1.3).

## 3. Goals & success metrics
All numbers are starting values to tune on the real test set (NFR-9) [Hypothesis].
| Goal | Metric | Target |
|---|---|---|
| Paper reads white (020) | Median luminance of non-ink pixels after cleanup; p5–p95 spread | ≥ 245; ≤ 12 levels |
| Strokes unchanged (020) | Stroke-width change on a synthetic stroke chart; ink-mask overlap (IoU) before and after on the real set | ≤ 0.5 px; ≥ 0.95 |
| Still legible (020) | Blind side-by-side check by the Product Owner or the volunteer: "clear, and the same signature" | ≥ 90% of the set |
| Frame hits the ink (021) | Share of the set where the auto frame holds all ink plus margin with no edit | ≥ 90% |
| No silent cut-off (021) | Results where ink is cut and no notice shows | 0 on the set |
| Responsive (020, 021) | 12 MP photo on the R1 low-end device: the screen stays responsive, progress shows, Cancel works; time is measured and reported | No time limit (Product Owner, 2026-12-05) |
| Privacy (020, 021) | New permissions, network classes, SDKs, log fields holding image data | 0 |

**Non-goals:** removing ruled-paper lines, stamps or printed text; handwriting recognition; drawing a signature on screen; AI or downloaded models; binarising, thickening, smoothing or redrawing strokes; forcing a ink colour (OQ-2); photo brightness or background fixes for photos (FEAT-002 non-goal); batch (FEAT-022); promising that a portal accepts the result.

## 4. User stories
- **US-1 (021)** As an applicant with a photo of my signature, I want the crop frame to start around my ink at the target shape, so that I do not frame it from scratch.
  - **AC-1.1** Given a photo with a signature off-centre and target 300×80, when the crop step opens with auto frame on, then the frame is 3.75:1, holds all ink plus margin and lies inside the image.
  - **AC-1.2** Given the auto frame, when I drag, zoom, rotate or nudge, then FEAT-002 behaviour applies and my edit is never overwritten.
  - **AC-1.3** Given I moved the frame, when I tap Reset, then the auto frame returns; when I tap Centre, then the frame is centred and keeps its size, as in FEAT-002; when I turn "Auto frame" off, then FEAT-002's default frame returns.
- **US-2 (021)** As an applicant, I want specks, a table edge and printed text ignored, so that the frame hugs my signature.
  - **AC-2.1** Given a photo with dust specks far from the signature, then the frame ignores them; given an i-dot close to the signature, then it stays inside the frame.
  - **AC-2.2** Given a dark table edge along one side of the photo, then the frame ignores it.
- **US-3 (021)** As an applicant, I want an honest result when the app cannot find or fit my signature, so that I never get a wrong crop without knowing.
  - **AC-3.1** Given a blank page or no ink, when the crop step opens, then FEAT-002's default frame shows with a short message and Continue works.
  - **AC-3.2** Given a signature touching the photo edge or too large for the target shape, then the frame is clamped inside the image and a "may be cut off" notice shows.
- **US-4 (020)** As an applicant with a shadowed, tinted photo, I want white paper and dark ink, so that the signature is easy to read.
  - **AC-4.1** Given a photo with a shadow gradient, when cleanup is on, then paper is white and strokes are readable in the preview and the exported file (section 3 targets).
  - **AC-4.2** Given blue ink, then it stays blue; given black ink, then it stays black (OQ-2).
  - **AC-4.3** Given any stroke, then edges keep intermediate tones; no jagged stair-steps appear at 100% zoom.
- **US-5 (020)** As a user, I want to see before and after and turn cleanup off, so that I decide with the real result.
  - **AC-5.1** Given cleanup is on, when I press "Compare with original", then I see the original region; when I release or toggle back, then I see the cleaned one.
  - **AC-5.2** Given the switch is off, then the buffer handed to FEAT-004 is pixel-identical to today's.
  - **AC-5.3** Given I start over with a new image, then the switch returns to its default (not remembered).
- **US-6 (020)** As a user, I want cleanup to never draw, thicken or invent strokes, so that the signature stays mine.
  - **AC-6.1** Given a photo of blank paper, when cleanup is on, then no ink-like mark appears (FR-14).
  - **AC-6.2** Given the stroke chart, then width changes by at most 0.5 px (FR-13).
- **US-7 (020, 021)** As a TalkBack, low-vision or non-English user, I want the controls and notices usable and in my language.
  - **AC-7.1** Given TalkBack, then the switch, Compare and "Auto frame" announce name and state, and the preview names its state ("cleanup on").
  - **AC-7.2** Given Arabic at 200% font, then controls mirror, nothing clips, and the image and frame keep their physical orientation.
- **US-8 (020, 021)** As a privacy-minded user, I want signature images to stay on the phone and leave no trace.
  - **AC-8.1** Given a run with cleanup and auto frame, then no log, setting, preset or file holds image data, frame coordinates or measurements, and temp copies are removed at finish, cancel or next start.
  - **AC-8.2** Given the release build, then the FEAT-016 gates pass with no new permission, network class or unlisted dependency.
- **US-9 (020, 021)** As the maintainer, I want a real test set handled safely, so that tuning does not leak anyone's signature.
  - **AC-9.1** Given the set, then it lives outside the repository and cloud sync, with a consent record per photo; given a volunteer asks, then their photos are deleted and the deletion is logged (section 10).

## 5. User flows
1. The user picks an image (FEAT-001) and a target (FEAT-005 or FEAT-011). Whether the signature tools apply follows OQ-1 (recommended: applied spec kind is signature, or the user switches "This is a signature" on).
2. The crop step opens. Ink detection runs in the background on a reduced decode (FR-1); the frame appears at the auto frame labelled "Auto frame" (FR-5, FR-6). The user adjusts it as usual.
3. A cleanup panel shows the switch and Compare (FR-15). The user checks before and after.
4. Continue: FEAT-002 renders W×H, cleanup runs on that buffer if on (FR-9), FEAT-004 compresses, FEAT-006 shows the real file, FEAT-007 exports.
5. Alternate: no ink found (FR-7); Fit mode (FR-8, FR-19); transparency (FR-18); Back keeps frame and switch for this image; Cancel stops work and removes temp copies; if cleanup fails, the user may continue without it (section 8).

## 6. Functional requirements
| ID | Feat | Requirement | Story | Priority |
|---|---|---|---|---|
| FR-1 | 021 (shared) | The system shall build an ink map from a reduced decode of the oriented source (long side ≤ 1,000 px [Assumption]) with plain image processing: a pixel is ink when clearly darker or more saturated than the local paper estimate. No model, no network, no new permission. FEAT-020 uses the same paper/ink classification. | US-1 | Must |
| FR-2 | 021 | Ink groups under 0.02% of the analysis image [Assumption] shall be ignored unless within one ink-box height of larger ink (i-dots, full stops, accents stay). | US-2 | Must |
| FR-3 | 021 | Ink groups that touch the image border and are thicker than a pen stroke, or cover over 15% of the image [Assumption], shall be ignored (table edge, shadow, hand). Thin ink touching the border shall be kept. | US-2 | Must |
| FR-4 | 021 | Where ink forms several clusters (signature plus printed name or date), the frame shall fit the cluster with the most ink. | US-2 | Should |
| FR-5 | 021 | The auto frame shall be the ink box plus a margin of 10% of its longer side per side [Assumption], widened on one axis to ratio W:H around the ink centre, shifted to stay inside the image, as an integer `cropRect` obeying FEAT-002 FR-8. If the largest frame of that ratio cannot hold the ink box, use it centred on the ink and show the "may be cut off" notice. | US-1, US-3 | Must |
| FR-6 | 021 | The auto frame shall be only the initial `cropRect` on the existing crop step; FEAT-002 controls, rotation and TalkBack actions are unchanged. It shall be recomputed on entry, rotation or target-ratio change only while the frame is unedited; a user edit is never overwritten. Reset returns to the auto frame; Centre keeps FEAT-002's meaning; turning "Auto frame" off returns FEAT-002's default frame. An unedited auto frame carries the text label "Auto frame". | US-1 | Must |
| FR-7 | 021 | If no ink is found (ink box under 16 px on the analysis image [Assumption]), the system shall use FEAT-002's default frame and show a non-blocking message. Continue is never blocked. | US-3 | Must |
| FR-8 | 021 | In FEAT-008 Fit mode the auto-frame controls shall be hidden; the Fill auto frame is kept and restored on return to Fill [Fact](docs/features/FEAT-008-fill-fit-modes/prd.md, FR-4). | US-1 | Must |
| FR-9 | 020 | Cleanup shall run after FEAT-002's render and before FEAT-004 (OQ-6) on the W×H buffer. Output: exactly W×H, 8-bit sRGB; the FEAT-002 FR-16 assertion shall run again after cleanup; failure hands off nothing and returns `CLEANUP_FAILED`. | US-4 | Must |
| FR-10 | 020 | Cleanup shall estimate local paper brightness (smooth, low-frequency) to flatten shadows, gradients and tint, and map paper to neutral white (R, G, B within 5 levels). The estimate shall not be dragged dark by ink covering 30% [Assumption] of the frame. | US-4 | Must |
| FR-11 | 020 | Ink shall be darkened by a continuous tone mapping: no hard threshold or binarisation; stroke-edge tones kept; the darkest 1% of ink pixels at luminance ≤ 60 [Hypothesis]. | US-4 | Must |
| FR-12 | 020 | Ink colour: keep the hue by default (ink pixels with enough chroma stay within 10° [Hypothesis]; black stays neutral). No conversion to another colour (OQ-2). | US-4 | Must |
| FR-13 | 020 | Cleanup shall be a per-pixel mapping from the pixel and the smooth background estimate. No sharpening, blur, smoothing, thickening, thinning, morphology, line removal or generated pixels. Checked by the stroke chart (≤ 0.5 px) and ink-mask IoU ≥ 0.95. | US-6 | Must |
| FR-14 | 020 | A gain cap shall stop faint pen, paper texture or noise becoming strokes: on a blank-paper photo ≥ 99.9% of pixels stay ≥ 235 [Hypothesis]. When mean paper luminance is under 60 or ink-to-paper contrast under 25 levels [Assumption], show a non-blocking notice; the result is still allowed. | US-6 | Must |
| FR-15 | 020 | The crop step shall offer a switch "Clean up signature" and a "Compare with original" control (hold, plus a toggle for non-gesture use). The preview applies the same function to the preview-resolution region. The exported file shall be what the switch shows. The state lives in memory for the current image only. | US-5 | Must |
| FR-16 | 020 | With the switch off, the buffer handed to FEAT-004 shall be pixel-identical to FEAT-002's. | US-5 | Must |
| FR-17 | 020 | On an already clean scan whose paper is at least 252, cleanup shall change ≥ 99% of pixels by ≤ 3 levels [Hypothesis]; a second pass changes them by ≤ 2. Paper below 252 is moved to white by FR-10, which is allowed. | US-4 | Should |
| FR-18 | 020 | For a source with transparency, the switch shall be disabled with a short note, and alpha shall never be altered. | US-4 | Must |
| FR-19 | 020 | In Fit mode cleanup shall touch the content rect only; borders stay opaque white [Fact](docs/features/FEAT-008-fill-fit-modes/prd.md, FR-9). | US-4 | Must |
| FR-20 | 020, 021 | Detection and cleanup shall run off the UI thread, show progress over 500 ms [Assumption], be cancellable, and remove all temp data [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-18). | US-8 | Must |
| FR-21 | 020, 021 | Every string shall be in `app_en.arb` with a description and in the 5 other languages through FEAT-019, with no concatenation. Notices are short and plain and never promise portal acceptance. | US-7 | Must |
| FR-22 | 020, 021 | Logs shall carry outcome codes only (e.g. `AUTO_FRAME_USED`, `NO_INK_FOUND`, `CLEANUP_FAILED`): no coordinates, brightness, sizes, histograms or ink counts. Nothing is saved to settings, presets or disk. | US-8 | Must |
| FR-23 | 020, 021 | The same source, frame, target, switch state and app version on the same device shall give the same pixels. | US-1, US-4 | Must |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance (021) | No time limit on any device (Product Owner, 2026-12-05: extra time on low-end phones is acceptable). Ink detection and auto frame run off the UI thread, the crop step stays usable with the default frame until the auto frame arrives, progress shows after 500 ms and Cancel works (FR-20). The time on the R1 low-end device (about 2 GB RAM [Assumption], FEAT-002 NFR-1) for a 12 MP source is measured and recorded, not gated. |
| NFR-2 | Performance (020) | No time limit for cleanup (Product Owner, 2026-12-05); it runs off the UI thread with progress and Cancel, and its time is recorded. Compare switches between the two prepared previews without recomputing, so it stays instant [Assumption]. |
| NFR-3 | Memory (020, 021) | Extra peak over FEAT-002 NFR-2 ≤ 50 MB [Assumption]. |
| NFR-4 | Accessibility | Controls ≥ 48 dp; state changes announced politely; notices use icon plus text; contrast AA [Assumption: project target]; 200% font without clipping; the preview has a text description of its state. |
| NFR-5 | Offline | Fully offline; no model, codec or file is downloaded. |
| NFR-6 | Localisation | Six languages; Arabic RTL with Western digits [Fact](CLAUDE.md, Localization); status AI-reviewed only. |
| NFR-7 | Reliability | No crash or ANR on blank white, all-black, 1×1, 200 MP or corrupt input: fall back to FEAT-002 behaviour. |
| NFR-8 | Privacy | See section 10. |
| NFR-9 | Test data | Three tiers: (1) CI: synthetic stroke charts only, labelled synthetic, in the repository. (2) Tuning: a public signature dataset the Product Owner downloaded (BHSig260 Bengali and Hindi, CEDAR; 16,680 grayscale scans, already cropped and clean [Fact](local check 2026-12-05: about 1,000×280 px, mean paper luminance about 246–250)), of which 315 genuine signatures, one per writer (100 Bengali, 160 Hindi, 55 CEDAR), are kept as grayscale PNGs in the local test-data folder (a fixed quick set of 60 for tuning, all 315 for the final check; the downloaded originals were deleted on 2026-12-06), used as ink sources for semi-synthetic test pages: a local script places each signature on a larger page (optionally recoloured blue, with a table edge) and degrades it with Augraphy (sparkfish/augraphy, a Python document-augmentation library; dev tool only, never in the app) [Fact](https://github.com/sparkfish/augraphy). The true ink box and ink mask are known, so the section 3 metrics are computed exactly. For the metric runs only augmentations that leave ink geometry unchanged are used: ShadowCast, LightingGradient, ReflectedLight, ColorPaper, NoiseTexturize, BrightnessTexturize, Gamma, LowLightNoise, SubtleNoise, Jpeg. Ink-altering ones (InkBleed, InkShifter, BleedThrough, InkMottling, Letterpress, Hollow, LowInk*) and geometric ones (Folding, Geometric, PageBorder) are used only in a separate robustness run with no stroke metric. Augraphy imitates paper, light and scanner effects, not a phone camera's perspective, focus or sensor; tier 3 covers those. Licence: the Product Owner confirmed on 2026-12-06 that the dataset licences allow this use. (3) Real phone photos: 50 photos selected on 2026-12-06 (42 by group plus every other photo with 1–3 signatures) from a crowdsourced hand-signature collection the Product Owner downloaded (275 readable phone photos, 6–16 MP, paper luminance median 170, so real indoor light; 57 with blue ink, 34 dark, 9 with strong shadows) [Fact](local check 2026-12-06). Most are sheets with about 10 signatures each, so they test cleanup, the several-clusters rule (FR-4) and robustness under real light, noise and blur, but they have no true ink mask or ink box. Tiers 2 and 3 therefore do different jobs: tier 2 gives the exact stroke and frame metrics, tier 3 the realism check. Tier 2 is optional: if Augraphy proves much harder to run than it is worth, it is dropped and the stroke and frame metrics are judged on tier 3 and the synthetic charts only (Product Owner, 2026-12-06). Tier 3 also gives the blind "clear and the same signature" review. No single-signature photos taken by users are available (OQ-5); the auto-frame check uses the few-signature photos and one-signature regions cut from the sheets. Never synthetic stand-ins presented as real; tiers 2 and 3 handled per section 10. |

## 8. Validation rules
| Input | Rule | Message |
|---|---|---|
| Auto frame | Integer `cropRect` inside the oriented source, ratio per FEAT-002 FR-8 | None shown; falls back to the default frame |
| Ink box | At least 16 px on the analysis image | "We could not find a signature. Adjust the frame yourself." |
| Frame vs ink | Frame holds the ink box | "Part of the signature may be cut off." |
| Cleanup input | Opaque 8-bit sRGB W×H | "Cleanup is not available for images with a transparent background." |
| Paper brightness | Mean paper luminance ≥ 60 | "This photo is dark. A photo in daylight gives a clearer result." |
| Ink contrast | Ink-to-paper contrast ≥ 25 levels | "The ink is faint. Cleanup may not help." |
| Cleanup output | Exactly W×H | "Cleanup did not work. Continue without it?" |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Shadow or glare | Shadow flattened (FR-10). Glare that hides ink cannot be recovered: no strokes invented, the faint-ink notice may show. |
| Coloured paper | Light tints become white. Paper close in colour to the ink may leave ink faint: contrast notice. |
| Ruled paper | Lines are not removed on purpose (non-goal). Pale lines may fade; dark lines stay and may widen the auto frame, which the user adjusts. |
| Faint pen | Gain cap (FR-14); notice; never invented strokes. |
| Blue ink | Hue kept (FR-12). |
| Stamp | Treated as ink: kept, may be in the frame; no removal. |
| Table edge in frame | Ignored by the frame (FR-3); cleanup leaves it as it is, only mapped by the same rule. |
| Very small signature | The frame fits the ink; FEAT-002's enlargement notice and confirmation apply [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-11). Under 16 px: fallback (FR-7). |
| Signature touching the edge | Thin ink at the border is kept; frame clamped; "may be cut off" notice (FR-5). |
| Already clean scan | Almost no change (FR-17); auto frame still works. |
| Dark photo | Notice (section 8); gain capped. |
| Blank page | No marks created (FR-14); auto frame falls back (FR-7). |
| Several ink clusters | Largest cluster wins (FR-4); user can adjust. |
| Transparent PNG | Cleanup disabled (FR-18); auto frame works on opaque pixels. |
| Fit mode | Auto frame hidden (FR-8); cleanup content only (FR-19). |
| Cancel, Back, app killed | Work stops; temp data removed; the original file is never modified [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-17). |
| Cleanup fails (memory, internal) | `CLEANUP_FAILED`; offer to continue without cleanup; never export a half-cleaned image. |

## 10. Compliance & data privacy
- **Money / payments / PCI-DSS:** none. No payment data; no PCI-DSS scope. Bangladesh Bank rules are not engaged by an on-device image tool [Hypothesis, consistent with docs/research/competitors.md, Market notes].
- **Personal data:** a signature image is identity-sensitive personal data [Fact](docs/product/vision.md, Compliance scope). Purpose: resize and clean the user's own image. It stays in memory and in temp files that follow FEAT-004 FR-20 rules; the ink map, analysis copy and cleaned buffer are never saved, cached across images, put in a thumbnail, or sent anywhere. Retention: until finish, cancel or next start. No consent screen needed beyond the existing privacy line, because nothing leaves the phone [Assumption].
- **No new exposure:** no INTERNET permission, no network class, no SDK, no model download, no analytics. Any new package goes through the FEAT-016 allow-list review (FR-8 to FR-10 there) [Fact](docs/features/FEAT-016-on-device-privacy/prd.md).
- **Logs:** enum codes only (FR-22), as in FEAT-002 FR-24 and FEAT-016. Uncaught error text may carry details [Hypothesis, FEAT-016 flag 6 and FR-18], so cleanup code never puts pixel data, paths or coordinates in exception messages.
- **Claims:** no new claim. Copy follows the FEAT-016 banned-claim list ("secure", "100%", "anonymous", "never leaves"); the existing temp-copy claim covers the new intermediates, which must be deleted by the same rules. Notices never say a cleaned signature meets a form's rules; some forms may need an unedited handwritten signature, so a short "check the form's rules" line is advised (OQ-10).
- **Screen exposure:** the crop step already hides from recent apps on Android 13+ [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-26); screenshots are not blocked.
- **Misuse:** the app only processes an image the user supplies, never draws or generates a signature, which limits its use for forgery; it cannot verify the signature is the user's [Hypothesis].
- **Public dataset (NFR-9 tier 2):** signatures of real people collected for research; the Kaggle copy has no licence file, and the Product Owner confirmed on 2026-12-06 that the licences allow use for this app. Generated pages are derived from real signatures and are handled like the source. Same handling as the real set below: outside the repository, cloud sync and backups; processed only by local scripts that output numbers; never opened in a chat or AI tool (this assistant included), never in docs, commits, screenshots, store art or the app.
- **Real photo set (NFR-9 tier 3):** the 50 selected photos are kept in a local test-data folder outside the repository, renamed R-001 to R-050, with EXIF, XMP and maker data removed byte for byte (80 of the source photos carried GPS) and a numbers-only manifest; a README there carries these rules and the deletion log.
- **Real test set rules (NFR-9 tier 3):** FEAT-016 NFR-8 allows synthetic fixtures only; tiers 2 and 3 need an explicit exception (OQ-5). Rules: adults only, own signature, written consent per volunteer ([PLACEHOLDER] consent record: purpose, where kept, deletion right); files renamed S-001…, location metadata removed, stored in one folder outside the repository, git, cloud sync and backups; never opened in a chat, AI tool or this assistant (images would be sent to a remote model), judged by the Product Owner or volunteer and by numeric metrics; never in docs, screenshots, commits or store art; copied to a test phone only while testing and deleted after; deleted at once on request, and in full within 30 days [Assumption] of the release decision, with a deletion log (count, conditions, date; no images).

## 11. Dependencies
- FEAT-002 (crop screen, render, FR-8, FR-16, FR-18), FEAT-008 (Fit), FEAT-011 (spec `kind` photo or signature), FEAT-004 (input contract, FR-20 cleanup), FEAT-006 (real-file preview), FEAT-016 (gates, banned claims), FEAT-019 (strings, six languages).
- FEAT-002 and FEAT-008 are Implemented: an initial-frame hint, the Reset meaning and the hidden controls need a PRD change with a version bump and Product Owner approval (OQ-4).
- Dependency direction: the roadmap lists FEAT-020 as FEAT-021's dependency; the shared ink step (FR-1) points the other way (OQ-3).
- Screens are designed with impeccable before any UI build [Fact](CLAUDE.md, Implementation). Engine work may start earlier.
- Content input: the real test set (NFR-9).

## 12. Open questions
- [x] **OQ-1** Decided 2026-12-06 (Product Owner): the recommended option. Where do the tools run? Recommended: when the applied spec kind is signature (cleanup on, auto frame on), and for any other image or manual target behind a "This is a signature" switch, off by default. Alternatives: signature kind only; any image always.
- [ ] **OQ-2** Ink colour. Recommended: keep the hue. Alternatives: add a "Make ink black" option (Could); forced black. Some forms require blue or black ink; the app does not judge.
- [ ] **OQ-3** Update the roadmap: shared ink step, FEAT-021 first, effort split (0.5 + 1.5 pw may not cover tuning on the real set).
- [ ] **OQ-4** Approve PRD changes to FEAT-002 and FEAT-008 (section 11).
- [x] **OQ-5** Decided 2026-12-06 (Product Owner): no new photos can be collected; proceed with the collected samples. The FEAT-016 NFR-8 exception is granted for tiers 2 and 3, which stay outside the repository; the photo collection is used on the Product Owner's word that its use is acceptable [Assumption]. The auto-frame acceptance check uses the tier-3 photos with 1–3 signatures and, as a proxy for a single-signature photo, regions cut from the multi-signature sheets around one signature with its surrounding paper (real light and noise; a single-signature photo taken by a user may still differ [Hypothesis]). Original question: Approve the FEAT-016 NFR-8 exception for tiers 2 and 3; confirm the crowdsourced photo collection's licence allows this use (the scan datasets were confirmed 2026-12-06); say who supplies 5–10 single-signature phone photos for the auto-frame check.
- [ ] **OQ-6** Cleanup on the final W×H buffer (recommended: keeps FEAT-002's contract and one resample) or at working resolution before the resample (better for small targets). Decide in Stage 6 with the test set.
- [ ] **OQ-7** Cleanup default ON for signature presets (recommended) or off.
- [ ] **OQ-8** Margin, speck and border thresholds, and the quality of 140×60 strips: tune on the set.
- [ ] **OQ-9** Ruled-line removal: out of scope now; revisit after set results (Later).
- [ ] **OQ-10** Wording of the "check the form's rules" line, and whether to show it.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft: FEAT-020 and FEAT-021 in one PRD (Product Owner direction) |
| 0.2 | 2026-12-05 | Product Owner: no time limit on low-end phones (NFR-1, NFR-2, section 3); test data in three tiers with the downloaded public signature dataset as semi-synthetic ink sources, licence check first (NFR-9, section 10, OQ-5) |
| 0.3 | 2026-12-06 | Augraphy named as the tier-2 page generator, with the augmentations allowed for stroke metrics; dataset licence confirmed by the Product Owner (NFR-9, section 10, OQ-5) |
| 0.4 | 2026-12-06 | Tier 3 now 42 real phone photos from a crowdsourced collection (mostly multi-signature sheets); tiers 2 and 3 given separate jobs; 5–10 single-signature photos still wanted for the auto-frame check (NFR-9, section 10, OQ-5) |
| 0.5 | 2026-12-06 | Real photo set 50 (all few-signature photos kept); Augraphy tier optional, dropped if it costs too much (Product Owner) |
| 0.6 | 2026-12-06 | OQ-1 decided (recommended option); OQ-5 decided: proceed with the collected samples, FEAT-016 NFR-8 exception granted, auto-frame check on few-signature photos and one-signature regions cut from sheets |
| 1.0 | 2026-12-06 | Approved by the Product Owner (/approve FEAT-020); covers FEAT-021 too. Non-blocking OQ-2, OQ-3, OQ-4, OQ-6 to OQ-10 stay open with their recommended defaults for the tech plan and tuning |
| 1.1 | 2026-12-06 | Clarification from the tech plan (OQ-A, OQ-B, Product Owner): AC-1.3 and FR-6 keep FEAT-002's Centre, the default frame comes from turning Auto frame off; FR-17 measured on paper ≥ 252. Under Discussion until re-approved |
| 1.1 | 2026-12-06 | Approved by the Product Owner (/approve FEAT-020) |
