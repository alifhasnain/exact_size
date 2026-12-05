---
id: ADR-010
title: Signature ink analysis and cleanup — pure Dart fixed-point engine in worker isolates; paper-field division and capped tone curve
status: Approved
version: 1.0
updated: 2026-12-06
links: [FEAT-020, FEAT-021, FEAT-002, FEAT-008, FEAT-016, ADR-001, ADR-003, ADR-004, ADR-005]
---

# ADR-010 — Where signature processing runs and which algorithm family

Format: lightweight [MADR](https://adr.github.io/madr/).

## Context
FEAT-020/021 need (a) ink detection on a reduced decode (≤ 1,000 px long side) that yields an ink box for the auto frame, and (b) a cleanup that flattens shadow and tint, whitens paper and darkens ink, as a per-pixel function of the pixel and a smooth paper estimate: no binarisation, morphology, sharpening or generated pixels (FR-1, FR-10 to FR-14). The same function must drive the preview and the export (FR-15), give the same bytes for the same inputs (FR-23), run off the UI thread with cancel (FR-20), stay within +50 MB (NFR-3), add no package, permission or network (FEAT-016), and be tunable on local test sets whose images may never leave the PC (NFR-9). There is no time limit (NFR-1, NFR-2). Existing native pieces: `es_codec` C via FFI (resample, orient, finish, bitmap lock; ADR-004/005), pixels in native memory (ADR-003). Changing the engine's location or algorithm family later means re-tuning every threshold and regenerating every golden, hence this ADR.

## Decision drivers
- Determinism and preview/export identity of the maths.
- Tuning loop: run the exact production code on the PC over 60–365 local images, numbers only.
- Least new native code and attack surface; no new dependency (FEAT-016).
- Memory: work in place on native buffers, no extra full-size copy.
- Speed is secondary (no time limit), but cancel must stay responsive.

## Options considered — where it runs
### Option A — Pure Dart, integer/fixed-point, in worker isolates, on native memory via `asTypedList`
- Good: runs unchanged as a host Dart CLI (`tool/sigbench`), so tuning uses production code without a device. Integer maths gives identical bytes on every ABI, stronger than FR-23 requires. Unit-testable with `dart test`. Zero-copy on ADR-003 buffers. No C, FFIgen or build-hook change; no new package.
- Bad: slower than NEON C [Hypothesis: 3–10×]; about 20–60 ns per pixel for the mapping [Hypothesis], so ~0.5–1.5 s for a 24 MP photo target, well under a second for signature targets and the ≤ 2048 preview. Acceptable with no time limit.

### Option B — C in `es_codec` (`es_ink.c`, `es_cleanup.c`) via FFI
- Good: fastest; same native memory; fits the existing package.
- Bad: ~600–900 lines of new C handling untrusted pixel data (fuzzing, sanitiser runs, CVE-style review); the bench needs a host build of `es_codec` per developer OS; connected-component labelling and cluster logic are awkward in C and easier to get wrong; two languages for one tunable algorithm.

### Option C — OpenCV through a pub package (for example `opencv_dart`)
- Good: ready adaptive threshold, connected components, filters.
- Bad: large native binaries (several MB per ABI) [Hypothesis], a new third-party native dependency for the FEAT-016 allow-list and CVE watch, float paths with less control over determinism; most of it unused.

### Option D — GPU fragment shader for the preview, CPU for the export
- Good: instant preview at any zoom.
- Bad: two implementations of one function break FR-15 by construction; GPU float precision varies by device; readback for export is awkward.

## Options considered — algorithm family
### F1 — Tile-percentile paper field + per-channel division + capped monotone tone curve with hue-preserving scaling; hysteresis ink map + connected components for detection
- Good: the paper field is tiny (≤ 32×32), frame-independent and shareable between detection, preview and export; per-pixel output meets FR-13 by construction; the 90th-percentile tile estimate stays paper-coloured with heavy ink; division neutralises tint (black stays black); the curve parameters adapt to measured ink and noise, so a second pass is near identity (FR-17).
- Bad: a hard cast-shadow edge inside one tile leaves a soft band; tile size is a tuning parameter.

### F2 — Adaptive binarisation (Sauvola/Otsu) and compositing ink over white
- Good: very clean white paper; simple.
- Bad: binarisation is a non-goal and breaks FR-11/FR-13 (jagged edges, width change). Acceptable only as a detection mask, where F1's hysteresis already serves.

### F3 — Morphological closing (large max/min filter) as background, then division
- Good: follows shadows more tightly than tiles.
- Bad: needs a radius above the widest stroke; large-radius filters cost far more; darkens near dark borders; more parameters for little gain on signatures.

## Decision
Recommend **Option A with F1**. Pinned rules: all pixel maths in integers or 16.16 fixed point; labelling in raster order with raster-order ties; all thresholds in one `CleanupParams` const class whose values are part of the app version; the analyzer and the render step share `Cleanup.apply` and the `CleanupPlan` (paper field + 1,024-entry LUT); cleanup runs in place on the final W×H buffer after FEAT-002's assert (FEAT-020 OQ-6), and the assert runs again. Final once the Product Owner approves.

## Consequences
- Easier: one implementation for app, CI and the bench; cross-device identical engine output; no native or dependency review.
- Harder: Dart performance must be watched on 24 MP photo targets; the engine must avoid float in pixel paths by review.
- Cheap escape: if measured time or cancel latency is unacceptable, move only the per-pixel `Cleanup.apply` kernel to C in `es_codec` behind the same signature; the integer spec and goldens keep the bytes identical. Detection stays in Dart.
- Follow-up: re-tune and regenerate goldens on any `CleanupParams` change; if F1 fails the tier-2/3 targets on strong shadows, revisit F3 for the field only (output stays per-pixel).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-06 | First draft |
| 1.0 | 2026-12-06 | Approved by the Product Owner (/approve ADR-010) |
