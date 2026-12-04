---
id: FEAT-015
title: Over-compression guard and honest "can't reach this size" message
status: Implemented
version: 1.0
updated: 2026-12-04
links: [ROADMAP, BRIEF, RESEARCH, FEAT-002, FEAT-004, FEAT-005, FEAT-006, FEAT-007, FEAT-008, FEAT-011, FEAT-016, FEAT-019, FEAT-020, FEAT-025, FEAT-027]
---

# FEAT-015 — Over-compression guard and honest "can't reach this size" message

## 1. Overview
FEAT-015 turns today's dead-end failure screen into one that says plainly what happened and offers a next step the user can act on: switch PNG to JPEG (verified by a probe), return from Fit to Fill, or edit the target. It also adds a soft warning on successful files whose JPEG quality was lowered to fit. It runs on-device and offline. It never exports a file that FEAT-004 would refuse, and it never changes the user's target without a tap. Release: MVP (R1 Phase B), Should, roadmap effort 0.8 pw, RICE 8000, confidence 80% [Fact](docs/roadmap.md, FEAT-015 row; Milestones, R1 Phase B). This PRD re-estimates effort at about 1.2 pw (section 11).

**Delta: what already ships and what this PRD adds.** Nothing in the left column is specified again here.
| Already delivered (not specified here) | Delta specified here |
|---|---|
| Failure reason codes, no file and no export on failure, closest size and direction [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-6, FR-11) | A "things to try" area and fixed actions on the failure screen (FR-2, FR-4, FR-12) |
| Quality floor (default 40) and `TOO_DEGRADED`, no export, no override [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-7, OQ-7, OQ-8) | A distinct, honest `TOO_DEGRADED` message (FR-3), and a soft warning band above the floor (FR-16). The floor value and the hard stop are unchanged (FR-17) |
| Minimum-KB lift, byte padding in JPEG comments and its notice [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-8) | Nothing |
| One JPEG probe for `PNG_ABOVE_MAX` that sets `jpegWouldFit`; basic message and hint strings exist [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-10; lib/features/compression/presentation/outcome_messages.dart). The shipped failure screen shows only the message: `announcementFor` and the result screen use `.message`, never `.hint` [Fact](lib/features/compression/presentation/compression_providers.dart; lib/features/export/presentation/result_screen.dart) | Show the suggestion; extend the probe to `PNG_BELOW_MIN`; the one-tap JPEG switch FEAT-006 and FEAT-004 left open (FR-5 to FR-9) |
| Rounding of failing sizes away from the target [Fact](docs/features/FEAT-006-preview-spec-check/prd.md, FR-6) | Reuse it for every size shown here (FR-13) |
| Success-state check, notices area, no acceptance claims; failure state "unchanged" [Fact](docs/features/FEAT-006-preview-spec-check/prd.md, FR-7, FR-18, FR-20) | A wording rule for all new text (FR-18) and two new notices on the success state (FR-7, FR-16) |
| Fill and Fit, border notices (FEAT-008, Approved, not yet Implemented) | Whether to suggest the other mode: answered here (FR-10, FR-11; FEAT-008 OQ-9) |

**Default behaviour without FEAT-015.** Failure screens show FEAT-004's message and Back, as today. Without FEAT-008, no mode suggestion exists.

## 2. Problem statement
**Who:** applicants whose image cannot reach the form's size window: a detailed photo against a small maximum, a flat signature PNG against a minimum, a very narrow range. **Pain:** today they see one sentence ("We can't reach [MIN]–[MAX] KB … Closest: [X] KB.") and a Back button, with no idea what to change. For `TOO_DEGRADED` the sentence is also slightly untrue: the app could make the file but refuses to, because it would look poor. The hints that exist in code are not shown [Fact](lib/features/compression/presentation/outcome_messages.dart; result_screen.dart).

**Evidence.** Research names an over-compression guard as part of gap 1 (Medium confidence) and a visible "cannot reach limit" message, instead of an oversize file, as a pattern to copy [Fact](docs/research/competitors.md, Gap 1; UX patterns). It records no competitor that explains a failure or suggests a fix, and no hands-on test of how tools handle minimum-KB or over-compression [Fact](docs/research/competitors.md, Research gaps). So "actionable suggestions" is a [Hypothesis] differentiator, not a benchmarked one. How many users hit a hard target is unknown: the roadmap assumes 40% [Assumption](docs/roadmap.md, FEAT-015 row). Clean signature PNGs falling below a 10–20 KB floor is plausible but unmeasured [Hypothesis](docs/features/FEAT-004-kb-range-compression/prd.md, section 11).

**Why now.** FEAT-004 and FEAT-006 are Implemented and both handed work here: the JPEG switch (FEAT-006 OQ-6), the `TOO_DEGRADED` hand-off (FEAT-004 AC-4.2) and the Fill suggestion (FEAT-008 OQ-9). The first-try goal (99%) counts only feasible targets [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, section 3); this feature is the user's route when a target is not feasible as stated.

## 3. Goals & success metrics
| Goal | Metric | Target |
|---|---|---|
| No silent bad file | Exported JPEGs with quality below the floor, in the corpus including suggestion-driven runs | 0 |
| Warned before export | Exported JPEGs with quality in the soft band that show no quality notice | 0 |
| No dead ends | Size failures in the test corpus whose screen offers at least one enabled way forward (Edit target, Choose another photo, Back) within 100 ms | 100% |
| Suggestions are true | Cases where the probe said "fits" and the switched real run did not return success | 0 (same pixels, window and settings, deterministic [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-15)) |
| No loops | Taps sequences in tests that run one (format, mode) combination twice for the same photo and spec | 0; at most 2 suggestion switches in a chain |
| Failure message not delayed | Time from FEAT-004's failure result to the message drawn | no regression vs today (≤ 100 ms [Assumption]) |
| Suggestions timely | Time from failure to suggestions drawn, up to 2 MP, 2 GB emulator profile | ≤ 3 s median, ≤ 8 s p95 [Assumption]; timing best effort per FEAT-004 test note |
| No acceptance claims | New strings, in 6 languages, that state or imply a form or portal will accept the file | 0 |
| Private logs | Sizes, quality numbers, dimensions or paths in logs and crash reports | 0 |
| Readable | Clipped or truncated text at 200% font in the longest language | 0 |
| Value (closed test, interview-based) | Closed-test users who hit a size failure and then reach an in-range file within 2 actions | ≥ 70% [Assumption]; no counters in R1 |

**Non-goals** (each is out for R1 and is not specified here):
- Export-anyway or a user control for the quality floor (FEAT-004 OQ-7; re-asked as OQ-2).
- Changing the floor value, per-kind floors, or any compression-engine change other than the probe and notice hooks listed in section 11.
- Suggesting Fill → Fit, JPEG → PNG, or computed new W×H or KB values; one-tap changes to the user's limits.
- Content checks, cleanup (FEAT-020, FEAT-021, FEAT-028, FEAT-029), online help pages or links, telemetry.
- Non-size failures (`INVALID_TARGET`, `UNSUPPORTED_INPUT`, `IMAGE_TOO_LARGE`, `OUT_OF_MEMORY_HANDLED`, `WRITE_FAILED`, `CANCELLED`): unchanged.

## 4. User stories
- **US-1** As an applicant whose photo can only reach the limit at very low quality, I want the app to say so plainly and tell me the smallest size it would accept making, so that I do not think it is broken or upload a poor file.
  - **AC-1.1** Given a 300 × 300 px JPEG target of 10–20 KB and a detailed test image that needs quality below the floor, when compression returns `TOO_DEGRADED`, then no file, preview or Save is shown, and the message says the app did not make the file because the quality would be too low, and shows the target and the smallest acceptable size in KB.
  - **AC-1.2** Given `TOO_DEGRADED` and `ABOVE_MAX`, when each message shows, then the texts differ: `TOO_DEGRADED` says the app chose not to make it; `ABOVE_MAX` says the image cannot be made that small. Both say the file would be too big.
  - **AC-1.3** Given any failure, when I look at the screen, then no "Matches", success or Save state is shown [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, AC-4.3).
  - **AC-1.4** Given FEAT-004 returns a failure, when the screen opens, then the message is drawn at once and suggestions follow later without moving the message.
  - **AC-1.5** Given the closest size is unknown (null), when the message shows, then the size sentence is left out, never "0 KB".

- **US-2** As a user whose PNG is too big, I want to be offered a JPEG only if it would really fit, so that I do not try a switch that fails.
  - **AC-2.1** Given a PNG target, `PNG_ABOVE_MAX`, and a probe that fits, when the screen opens, then I see "Make a JPEG instead" with the line "Only if your form accepts JPEG." The format has not been changed.
  - **AC-2.2** Given I tap it and the run succeeds, when the result screen opens, then the file is a JPEG inside the window, a notice says I changed the format from PNG to JPEG and to check my form allows it, and FEAT-006's Format row compares against JPEG.
  - **AC-2.3** Given the probe does not fit, when the screen opens, then no JPEG suggestion appears and Edit target is still available.
  - **AC-2.4** Given I used the switch, when I start another photo, then the target step still shows PNG, the format I typed.
  - **AC-2.5** Given I tap Cancel during the switched run, when it stops, then I am at the crop step with the original PNG target.
  - **AC-2.6** (Should) Given a source with transparency, when the JPEG suggestion shows, then it adds "Transparent areas become white."
  - **AC-2.7** Given the whole test corpus, when the probe says "fits", then the switched run returns success in 100% of cases.

- **US-3** As a user with a clean signature PNG that is below the minimum KB, I want to know why and what I can try, so that I am not stuck.
  - **AC-3.1** Given a 140 × 60 px clean signature, PNG, 10–20 KB, when `PNG_BELOW_MIN` occurs, then the message says the file would be too small, shows the closest size, and no filler is added to the PNG [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, AC-3.3).
  - **AC-3.2** Given the JPEG probe fits (padding counts, as in FEAT-004 FR-8), when the screen opens, then the JPEG suggestion is shown; after the switch, the result screen shows FEAT-004's padding notice and the format-change notice.
  - **AC-3.3** Given the probe does not fit, when the screen opens, then the screen offers Edit target and the line that a larger picture size makes a larger file, only if the form allows.

- **US-4** As a user who chose Fit, I want to be told when borders may be the reason my file is too small, so that I can try Fill.
  - **AC-4.1** Given FEAT-008 is shipped, mode Fit with borders, and `PNG_BELOW_MIN` or `BELOW_MIN`, when the screen opens, then "Try Fill" is shown with the words "may help" and a line that Fill crops the edges; no claim that it will work.
  - **AC-4.2** Given I tap "Try Fill", when the crop step opens, then Fill is selected, my earlier crop is restored [Fact](docs/features/FEAT-008-fill-fit-modes/prd.md, AC-3.1), and compression does not run until I tap Continue.
  - **AC-4.3** Given mode Fill, or Fit without borders, or reason `TOO_DEGRADED`, `ABOVE_MAX`, `PNG_ABOVE_MAX` or `NO_FIT`, when the screen opens, then no mode suggestion appears. Fit is never suggested.
  - **AC-4.4** Given FEAT-008 is not shipped, when any failure shows, then there is no mode suggestion.

- **US-5** As a user who may have mistyped the limit, I want to change my target easily, without the app changing it for me.
  - **AC-5.1** Given any size failure, when I tap Edit target, then the target step opens with all typed values and my photo kept [Fact](docs/features/FEAT-005-manual-target/prd.md, AC-8.1, FR-10).
  - **AC-5.2** Given any failure, when I look at the screen, then no control sets a new KB or pixel value for me. Size numbers appear only as information, with "only if your form allows".
  - **AC-5.3** Given 300 × 300 px and a 3 KB maximum (`ABOVE_MAX`), when the screen opens, then no probe runs, the closest size is shown, and Edit target and the photo tip are offered.
  - **AC-5.4** Given `NO_FIT` on a very narrow range (for example 49–50 KB), when the screen opens, then it says the range is very narrow and offers Edit target.

- **US-6** As a user whose file fit only at lowered quality, I want a warning before I upload, so that I can check the picture.
  - **AC-6.1** Given a JPEG success whose quality is in the soft band (floor up to but not including `qWarn`), when the result screen opens, then a notice above Save and Share says the quality was lowered to fit and to check the preview. No quality number is shown.
  - **AC-6.2** Given quality at or above `qWarn`, or a PNG, when the result screen opens, then no quality notice is shown.
  - **AC-6.3** Given a JPEG raised to the floor by quality 100 or padding, when the result screen opens, then no quality notice is shown.
  - **AC-6.4** Given the whole corpus, including runs started from a suggestion, when files are exported, then none has quality below the floor.
  - **AC-6.5** Given the notice, when I read it, then it says nothing about a portal accepting the file.

- **US-7** As a user, I want to never be trapped in a loop of suggestions, so that I always have a way out.
  - **AC-7.1** Given any size failure, when probes are running, then Edit target, Choose another photo and Back are enabled.
  - **AC-7.2** Given I switched PNG to JPEG and that run failed, when the new failure shows, then no format suggestion appears again, and if no suggestion remains the screen says it has tried the options it can.
  - **AC-7.3** Given any sequence of up to 4 suggestion taps in tests, when the runs finish, then no (format, mode) combination ran twice for the same photo and spec.
  - **AC-7.4** Given I edit the target or choose another photo, when I return, then the tried list starts empty.
  - **AC-7.5** Given I double-tap a suggestion, when the run starts, then only one run starts.

- **US-8** As a TalkBack, large-font, Arabic or Hindi user, I want the failure screen readable in my language, so that I understand my options.
  - **AC-8.1** Given TalkBack, when a failure shows, then the message is announced as today; when the suggestions are ready, one polite announcement says how many things there are to try; focus does not move on its own.
  - **AC-8.2** Given each button, when focused, then TalkBack reads what it does and the caveat, for example "Make a JPEG instead. Only if your form accepts JPEG."
  - **AC-8.3** Given 200% font in the longest language, when the screen opens, then nothing is clipped, there is no horizontal scroll, and every action is reachable by scrolling.
  - **AC-8.4** Given any of the 6 languages, when I read the screen, then every FEAT-015 string is translated; in Arabic the layout mirrors and numbers, "KB" and format names are left-to-right, unbroken, with digits 0-9 [Fact](CLAUDE.md, Localization).
  - **AC-8.5** Given any suggestion, when I read it, then status is never by colour alone, and touch targets are at least 48 dp.

- **US-9** As an operator or a user with an identity photo, I want nothing about my image kept, logged or sent, so that suggestions do not expose it.
  - **AC-9.1** Given a session with failures and suggestions, when release logs and crash reports are read, then they hold only the enum codes in section 5.
  - **AC-9.2** Given airplane mode, when I use every flow here, then it works with no network call.
  - **AC-9.3** Given probes finish, are cancelled or fail, when app storage and memory are inspected, then no probe file remains and probe pixels are released.
  - **AC-9.4** Given I leave the failure screen, when the next customer's photo reaches it, then nothing from the earlier suggestions, tried list or sizes is shown.

## 5. User flows
**Main flow (PNG too big)**
1. FEAT-004 returns a size failure. The screen draws FEAT-004's message at once, with Edit target, Choose another photo and Back enabled (FR-2, FR-19).
2. For `PNG_ABOVE_MAX` and `PNG_BELOW_MIN` one JPEG probe runs off the UI thread, in memory, with a visible "Checking options" state (FR-5).
3. When the probe ends, the suggestion engine builds at most 2 conditional items from the catalog below (FR-4) and announces them once (FR-21).
4. The user taps "Make a JPEG instead". The format is overridden for this run only and compression runs again (FR-6).
5. Success: FEAT-006 shows its check against the run's spec, plus the format-change notice (FR-7). Failure: the screen runs again from step 1 with the tried list updated (FR-15).

**Suggestion catalog (FR-4).** Conditional items are listed in order; Edit target, Choose another photo and Back are always present.
| Reason | Direction | Conditional items |
|---|---|---|
| `TOO_DEGRADED` | too big | photo tip (FR-14) |
| `ABOVE_MAX` | too big | photo tip |
| `PNG_ABOVE_MAX` | too big | JPEG switch if the probe fits; photo tip |
| `PNG_BELOW_MIN` | too small | JPEG switch if the probe fits; Fill if Fit with borders |
| `BELOW_MIN` | too small | Fill if Fit with borders |
| `NO_FIT` | narrow range | none; the message explains the range is very narrow |

**Alternate flows**
- **Probe fails, times out or lacks memory:** suggestions are left out, the failure message and fixed actions stay, `PROBE_SKIPPED` is logged (FR-19).
- **Fill suggestion tapped:** pop to the crop step with Fill selected; the user taps Continue (FR-10).
- **Edit target tapped:** pop to the target step; values and photo kept (FR-12).
- **Cancel during a switched run:** back to the crop step; the format override is discarded (AC-2.5).
- **Chain exhausted:** the screen says it tried the options it can; fixed actions remain (FR-15).
- **Success in the soft band:** FEAT-006's success state with the quality notice (FR-16).

**Outcome codes (enum only, FR-20):** `SUG_FORMAT_JPEG`, `SUG_MODE_FILL`, `SUG_TIP_PHOTO`, `SUG_NONE_LEFT`, `SUG_TAPPED`, `PROBE_SKIPPED`, `NOTICE_QUALITY_LOWERED`, `NOTICE_FORMAT_CHANGED`.

## 6. Functional requirements
| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | **Scope.** The system shall apply this feature only to the size failures `TOO_DEGRADED`, `ABOVE_MAX`, `NO_FIT`, `BELOW_MIN`, `PNG_ABOVE_MAX` and `PNG_BELOW_MIN`, and to the quality notice of FR-16. All other reasons keep FEAT-004's message and Back unchanged. FEAT-004's reason codes, quality floor, KB window and no-export rule are unchanged. | US-1 | Must |
| FR-2 | **Failure screen.** The system shall show FEAT-004's message first and without delay, then the conditional items (at most 2), then the fixed actions Edit target, Choose another photo and Back, which shall be enabled from the first frame and during probes. | US-1, US-7 | Must |
| FR-3 | **Honest `TOO_DEGRADED`.** The message shall say the app did not make the file because quality would be too low, state the target and the smallest acceptable-quality size, and shall differ from the `ABOVE_MAX` text. If the size is unknown it shall omit that sentence. | US-1 | Must |
| FR-4 | **Suggestion engine.** The system shall choose conditional items with a pure function of (reason, direction, target format, mode, border presence, transparency, probe result, tried list) following the catalog in section 5. It shall show at most 2 items. | US-2, US-3, US-4 | Must |
| FR-5 | **Probe.** For `PNG_ABOVE_MAX` and `PNG_BELOW_MIN` the system shall run one JPEG probe: FEAT-004's own size search on the same pixels with only the format changed, using the same window, quality floor and metadata (FEAT-010, FEAT-018 bytes) so it judges the final file, never an estimate. It shall return only fits or not, plus an enum reason, and keep no file. For `PNG_ABOVE_MAX` it shall reuse `jpegWouldFit`. | US-2, US-3 | Must |
| FR-6 | **Format switch.** The system shall offer a JPEG switch only for a PNG target and only when the probe fits. A tap shall run compression again with the format overridden for that run only. The app shall never switch the format on its own [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-10). | US-2, US-3 | Must |
| FR-7 | **Format-change notice.** After a switched run succeeds, the result screen shall show one notice before Save and Share that the user changed the format from PNG to JPEG and should check the form allows it. FEAT-006 checks against the run's spec. The typed target and its format in the target step shall stay as the user entered them. | US-2 | Must |
| FR-8 | When the source has transparency, the JPEG suggestion should add that transparent areas become white [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, FR-12). | US-2 | Should |
| FR-9 | When the probe's quality falls in the soft band, the JPEG suggestion should add "at lower quality". The number shall not be shown. | US-2 | Should |
| FR-10 | **Fill suggestion (answers FEAT-008 OQ-9).** When FEAT-008 is shipped, the mode is Fit, borders exist, the reason is `PNG_BELOW_MIN` or `BELOW_MIN`, and it was not tried, the system shall offer "Try Fill" worded as "may help" (no probe). A tap shall return to the crop step with Fill selected and the crop restored, and shall not run compression; FEAT-008's own confirmations still apply. | US-4 | Should |
| FR-11 | The system shall never suggest Fill → Fit or JPEG → PNG. | US-4, US-7 | Must |
| FR-12 | **Edit target.** The system shall always offer Edit target on a size failure, returning to the target step with typed values and the photo kept. It shall never offer a one-tap or prefilled change of the maximum KB, minimum KB or W×H. | US-5 | Must |
| FR-13 | **Size information.** The Edit target item shall give, as information, the closest size in KB using FEAT-006's round-away-from-target rule [Fact](docs/features/FEAT-006-preview-spec-check/prd.md, FR-6), and one line that a smaller (too big) or larger (too small) picture size changes the file size "only if your form allows". | US-5 | Must |
| FR-14 | **Photo tip.** For `TOO_DEGRADED`, `ABOVE_MAX` and `PNG_ABOVE_MAX` the system should show one tip that a photo with a plain background and even light makes a smaller file [Hypothesis], with a Choose another photo action. | US-5 | Should |
| FR-15 | **Loop guard.** The system shall keep, in memory only, the list of (format, mode) combinations tried for this photo and spec, never offer a combination already tried, allow at most 2 suggestion switches in a chain, and show "we've tried the options we can" when a switch was tried and no conditional item remains. The list shall clear on edit target, choose another photo, start over and leave. | US-7 | Must |
| FR-16 | **Quality guard, soft band.** When a JPEG success used a quality in [floor, `qWarn`), the system shall add the notice "quality lowered to fit, check the preview" to the success notices, shown before Save and Share through FEAT-006's notice area. `qWarn` shall default to 60 [Assumption], tuned on FEAT-004's synthetic set with the floor. No notice for PNG or for files raised by quality 100 or padding. No number shall be shown or logged. | US-6 | Should |
| FR-17 | **Hard stop unchanged.** The system shall not lower or bypass the floor, and shall offer no export-anyway or user floor control. A test shall assert no exported JPEG has quality below the floor, including suggestion-driven runs. | US-6 | Must |
| FR-18 | **No acceptance claims.** No FEAT-015 string, label, announcement or text alternative shall say or imply that a form, portal or officer will accept, approve, pass or validate the file. Conditions such as "only if your form accepts JPEG" are allowed. English strings shall pass a banned-phrase check; translations are checked in the back-translation review. | US-6, US-8 | Must |
| FR-19 | **Probe limits.** Probes shall run off the UI thread, one at a time, be cancellable, reuse the pixel buffer read-only, and be time-boxed. If a probe fails, times out or lacks memory, the suggestions shall be left out and the failure message and fixed actions shall stay. | US-7 | Must |
| FR-20 | **Privacy and logs.** Logging shall use only the enum codes in section 5 through the shared wrapper [Fact](lib/features/compression/data/outcome_log.dart). No quality number, size, dimension, path or name shall be logged, put in a crash report or passed to any SDK. Probe pixels shall live in memory only and be released on leave; any probe file shall sit in app-private cache and be deleted. | US-9 | Must |
| FR-21 | **Accessibility behaviour.** The system shall announce the suggestions once, politely, when ready; not move focus; give each button an accessible name that states its effect and caveat; and keep status out of colour alone. | US-8 | Must |
| FR-22 | State (suggestions, tried list, notices) shall survive rotation, font and language changes without running probes or compression again. | US-7, US-8 | Must |
| FR-23 | All new strings shall be in `app_en.arb` with ICU placeholders and translated through `/l10n-translate` into es-419, pt-BR, hi, id and ar, status "AI-reviewed only". No string is built by concatenation. Numbers and units are isolated left-to-right text. | US-8 | Must |
| FR-24 | A suggestion tap shall start at most one run; repeated taps shall be ignored until it ends. | US-7 | Should |
| FR-25 | **Won't in R1:** export-anyway, per-kind floors, a user floor control, Fill → Fit, computed W×H or KB suggestions, mode probe, online help links. | US-1 | Won't |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | Failure message not delayed (section 3). One probe per failure, at most 10 encode passes [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, NFR-1). Suggestions ready ≤ 3 s median, ≤ 8 s p95 for targets up to 2 MP on the 2 GB emulator profile [Assumption]; timing best effort, as FEAT-004's test note. |
| NFR-2 | Memory | Probe adds at most [Assumption] 60 MB peak above FEAT-004's 150 MB for 2 MP, reusing the pixel buffer. On a failed pre-check the probe is skipped (FR-19), never a crash. |
| NFR-3 | Truthfulness | "Probe fits" implies "switched run succeeds" on 100% of the corpus; the probe and the real run share one code path. |
| NFR-4 | Accessibility | TalkBack live region for the message as today plus one polite announcement (FR-21); touch targets ≥ 48 dp; reflow at 200% font with no clipping, truncation or horizontal scroll; contrast ≥ 4.5:1 text and 3:1 icons [Assumption: WCAG 2.x AA chosen by this PRD]; reduced-motion respected for the "Checking options" state. |
| NFR-5 | Offline / poor network | Fully offline; no network call; no online help link (FR-25). FEAT-016 verifies. |
| NFR-6 | Localisation | English, es-419, pt-BR, hi, id, ar (RTL, Western digits 0-9) via `/l10n-translate`, status "AI-reviewed only", never "native-quality" [Fact](CLAUDE.md, Localization). About 14 new strings [Assumption]; each at most 2 short sentences. |
| NFR-7 | Privacy | Section 10. Enum codes only (FR-20). |
| NFR-8 | Testability | The engine and the notice rule are pure functions with table tests for every reason × format × mode × border × tried-list case; widget tests for the failure screen; FEAT-004, FEAT-006 and FEAT-007 suites pass unchanged except tests changed on purpose (section 11). |
| NFR-9 | Maintainability | `qWarn`, the probe time box and the string budget are named constants in one place; `qWarn` must be above the floor and at most 100. |
| NFR-10 | Compatibility | Android 9 (API 28) to latest, tested on the API 28 and latest 2 GB emulators [Fact](docs/roadmap.md, Phase A exit). Real-device behaviour is [Hypothesis] until tested. |

## 8. Validation rules
This feature takes no typed input. The rules guard its inputs and state. English drafts of strings are proposals for `/l10n-translate`.
| Field / input | Rule | Message or behaviour |
|---|---|---|
| Failure reason | One of the six size reasons (FR-1); anything else | Unchanged FEAT-004 message; no FEAT-015 items |
| Closest size | Present and a number, else omitted (AC-1.5) | Size sentence left out |
| Closest size shown | Rounded away from the target (FR-13) | "Closest: [X] KB" |
| Format override | Only PNG → JPEG, only after a fitting probe (FR-6) | "Make a JPEG instead" + "Only if your form accepts JPEG." |
| Mode override | Only Fit → Fill, with borders, only for the two too-small reasons (FR-10) | "Try Fill" + "may help" + "Fill crops the edges." |
| Tried list | A combination already tried is never offered (FR-15) | "We've tried the options we can. Check the limits on your form." |
| `qWarn` | Greater than the floor, at most 100 (NFR-9) | Build-time check |
| `TOO_DEGRADED` text | FR-3 | "To fit [RANGE] KB this picture would need very low quality, so we didn't make it. The smallest we'd make is about [X] KB." |
| Edit target info | FR-13 | "A smaller picture size makes a smaller file. Change it only if your form allows." / "A larger picture size makes a larger file. Change it only if your form allows." |
| Photo tip | FR-14 | "A photo with a plain background and even light makes a smaller file." |
| Quality notice | FR-16 | "To fit your size limit, the quality was lowered. Check the preview before you upload." |
| Format-change notice | FR-7 | "You changed the format from PNG to JPEG. Check that your form allows it." |
| Probe running | FR-19 | "Checking options" |
| Banned stems in any string | accept, approve, pass, valid, guarantee, safe to upload (and translations) | Build and review check (FR-18) |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Impossible target (300 × 300 px, 3 KB max) | `ABOVE_MAX`; no probe; closest size, Edit target, photo tip (AC-5.3) |
| Tiny range (2 KB max) or very narrow (49–50 KB) | `ABOVE_MAX` or `NO_FIT`; explanation of the narrow range; Edit target only (AC-5.4) |
| Floor needs quality below 40 | `TOO_DEGRADED` message; no export (AC-1.1) |
| PNG above max, JPEG would fit | JPEG suggestion; after the tap the run is a JPEG with the format-change notice (US-2) |
| PNG above max, JPEG would not fit | No format suggestion; Edit target and tip (AC-2.3) |
| Flat signature PNG below the minimum | JPEG suggestion if the probe fits, with padding disclosed by FEAT-004; no padding on PNG (AC-3.1, AC-3.2) |
| Signature versus photo | Same rules for both; the app does not detect the kind. Tips are generic (OQ-4). Thin signature strokes at qualities in the soft band get the generic quality notice |
| Signature JPEG below the minimum | FEAT-004 pads it; FEAT-015 adds nothing |
| Soft-band success | Quality notice before export (AC-6.1); never a number |
| Probe fits but at soft-band quality | The suggestion adds "at lower quality" (FR-9); the real run shows the quality notice |
| Transparent source, PNG too big | JPEG suggestion adds that transparent areas become white (AC-2.6); FEAT-004's flatten notice follows |
| Fit with borders, `PNG_BELOW_MIN` | "Try Fill" with "may help" (AC-4.1); no Fit suggestion in any case (AC-4.3) |
| Fit but the image already has the target shape | No borders, so no mode suggestion [Fact](docs/features/FEAT-008-fill-fit-modes/prd.md, US-7) |
| Very large source (50 MP) | FEAT-002 decodes it down; probes see target-size pixels only |
| Very large target (up to 24 MP) | The probe may lack memory: skipped, no crash, message and fixed actions stay (FR-19) |
| Suggestion loop (PNG → JPEG fails, then Fit → Fill fails) | Each combination offered once; at most 2 switches; then "we've tried the options we can" (AC-7.2, AC-7.3) |
| JPEG switch run fails with `TOO_DEGRADED` | New failure screen; no format suggestion; Edit target and tip |
| User cancels the switched run | Back to the crop step with the original target (AC-2.5) |
| User edits the target or picks another photo | Tried list cleared (AC-7.4) |
| App backgrounded during a probe | Probe cancelled; no files left; the failure message stays (FR-20) |
| Rotation, font or language change | State kept; no new probe or run (FR-22) |
| Double tap on a suggestion | One run (AC-7.5) |
| Probe and real run disagree | Treated as a defect; the real run result is shown as is; `PROBE_SKIPPED` is not used to hide it; tests target 0 (NFR-3) |
| `closestBytes` unknown | Size sentence omitted (AC-1.5) |
| Non-size failures | Unchanged (FR-1) |
| Photo of a payment card or another sensitive item | ExactSize cannot know; handled like any image, never read, logged or sent [Fact](docs/features/FEAT-006-preview-spec-check/prd.md, section 9) |

## 10. Compliance & data privacy
- **Money / payments involved? PCI-DSS scope?** N/A — reason: FEAT-015 shows messages and re-runs image compression; it handles no card number, token, merchant credential, wallet or money. Store billing for the ad-free tier belongs to FEAT-026 and is outside this feature. A user could pick a photo of a card; the app never reads, detects, stores, logs or sends it, as in FEAT-006 [Assumption: legal reading to be confirmed with FEAT-007 OQ-10].
- **Bangladesh Bank requirements that apply:** N/A — reason: no payment instrument, wallet, payment service or money movement and no financial data, so no Bangladesh Bank payment or PSP/PSO rule is engaged [Assumption](docs/product/vision.md, Compliance scope) [Hypothesis](docs/research/competitors.md, Market notes). Revisit if the product ever takes payments itself or sends images to a server.
- **Personal data, purpose, retention, consent:**
  - Photos and signatures are personal data; signatures are identity-sensitive, faces can be biometric-adjacent, students include minors [Fact](docs/features/FEAT-004-kb-range-compression/prd.md, section 10). Purpose here: judge whether a different format or mode would fit.
  - Processing stays on-device and offline, as FEAT-016 requires. The probe and the switched run use the same in-memory pixels; nothing is uploaded and no cloud or AI service is called.
  - Retention: none by this feature. The tried list and suggestion state live in memory and are cleared on edit target, choose another photo, start over and leave. No recents, history or saved suggestions.
  - Consent: none collected, so none needed.
  - **Logging rule:** only the enum codes in section 5. Never the JPEG quality, closest or probe sizes, dimensions, KB values, paths or names, in debug or release builds and crash reports. These numbers are image-derived: a quality or size figure can fingerprint an image.
  - **Privacy flags raised proactively.** (1) **Probes create extra candidate images** in memory; they are kept off disk, read-only on the buffer, and released on leave (FR-20). (2) **Behaviour data:** which suggestion a user tapped is behavioural; it is an enum, local only, and FEAT-027 (not in R1) must keep it local-only or opt-in. (3) **Ads:** the ad SDK (FEAT-025) must receive no failure code, quality, size or suggestion from this feature, and an ad must never move or cover the action buttons. (4) **Operator devices:** the next customer must never see the previous screen's state (AC-9.4). (5) **Screens:** the failure screen shows no image, so the recents thumbnail holds no photo here; the crop step it returns to keeps FEAT-002's protection [Fact](docs/features/FEAT-002-crop-resize/prd.md, FR-26). (6) **No external help links:** a link out would add network use and a data trail. (7) **Children's privacy:** nothing collected from under-13 users.
  - **Play Data safety [Hypothesis, verify before release]:** FEAT-015 sends nothing off the device and adds no "data collected" entry.
  - Examples and tests use synthetic images and `[PLACEHOLDER]` values, for example `exactsize-300x300-[TOKEN].jpg`; never real photos, signatures or cards.

## 11. Dependencies
- **FEAT-004 (Implemented):** `CompressionFailure` fields, `jpegWouldFit`, the search function, the floor. Change requests for a FEAT-004 v1.4: a JPEG probe for `PNG_BELOW_MIN` as well as `PNG_ABOVE_MAX` (FR-5); a new notice `qualityLowered` computed from the quality used (FR-16); a distinct `TOO_DEGRADED` message (FR-3). The Stage 6 check that `closestBytes` for `TOO_DEGRADED` is the size at the floor quality [Assumption] (OQ-7).
- **FEAT-006 (Implemented):** its FR-20 keeps the failure state unchanged and its OQ-6 leaves the JPEG switch to this feature, so this PRD needs a change request to FEAT-006: allow the failure state to gain the area in FR-2, and show the two new notices (FR-7, FR-16) in its notice area. Rows, verdict and the existing tests stay unchanged.
- **FEAT-005 (Implemented):** typed values and photo are kept when going back to the target step; the format override must not write into them (FR-7, AC-2.4).
- **FEAT-007 (Implemented):** failure branch, Choose another photo, the leave sequence. Its suite is the regression gate.
- **FEAT-008 (Approved, not Implemented):** mode and border presence must reach the result screen (its AC-4.2 already needs this); FEAT-015's Fill suggestion is inert until it ships. FEAT-008's OQ-9 is answered by FR-10 and FR-11.
- **FEAT-002 (Implemented):** the crop step must accept a "select Fill" command on return, with crop state restored.
- **FEAT-011:** a preset's kind (photo or signature) could later vary tips (OQ-4). **FEAT-020, FEAT-021 (Proposed):** a signature cleanup suggestion may be added later; none is specified now.
- **FEAT-016:** no-network check and privacy copy. **FEAT-019:** six-language strings. **FEAT-025:** ad placement limits (section 10). **FEAT-027:** local-only counters, not in R1.
- **UI design:** the failure screen is a real screen. The Product Owner is told before design, and it is designed with impeccable on Material 3, one short pass [Fact](CLAUDE.md, Implementation; Budget).
- **Effort re-estimate:** about 1.2 pw [Assumption] against 0.8 pw in the roadmap. Breakdown: FEAT-004 hooks (probe for PNG, notice, message) 0.2; suggestion engine, loop guard and tests 0.3; failure screen, FEAT-006 notices, navigation, accessibility, FEAT-007 regression 0.4; strings in 6 languages via `/l10n-translate` 0.15; `qWarn` tuning and probe timing on emulators 0.15. Trimmed to Musts only (no FR-8, FR-9, FR-10, FR-14, FR-16, FR-24) about 0.9 pw. Adds about 0.4 pw to R1's 25.8 pw (about 26.2 pw). RICE would fall from 8000 to about 5333 (4000 × 2 × 0.8 ÷ 1.2), still Should. Earlier features grew more than 2× at Stage 6 [Fact](docs/roadmap.md, FEAT-002 and FEAT-004 rows), so an overrun is a [Hypothesis]-level risk. Stage 6 re-estimates; the roadmap row is not edited here.

## 12. Open questions
Product Owner approved 1.0 on 2026-12-01 without answering, so each recommendation below is the decision.
- [x] **OQ-1 (non-blocking) Mode suggestion direction (FEAT-008 OQ-9).** Should the app suggest the other mode? **Recommendation:** suggest Fit → Fill only, for the two too-small reasons and only when Fit has borders (FR-10). Do not suggest Fill → Fit: it adds borders many forms do not allow, shrinks the subject, and its benefit is a [Hypothesis]. A mode that changes how the picture looks should be the user's own choice.
- [x] **OQ-2 (non-blocking) Export-anyway for `TOO_DEGRADED` (re-asks FEAT-004 OQ-7).** A poor but in-range file might still pass a portal; without it some users hit a dead end. **Recommendation:** no in R1 (FR-17, FR-25). Revisit after the closed test if interviews show real dead ends; it would need its own warning copy and PO decision.
- [x] **OQ-3 (non-blocking) Soft band.** Show the quality notice at all, and at what `qWarn`? **Recommendation:** ship it as a Should with `qWarn` 60 [Assumption], tuned with the floor on the synthetic set; it is the first cut if effort grows.
- [x] **OQ-4 (non-blocking) Photo versus signature.** Per-kind floor or per-kind tips? **Recommendation:** no in R1; FEAT-004 OQ-8 decided one floor. Revisit after tuning shows signature strokes break up above the floor.
- [x] **OQ-5 (non-blocking) Mode probe.** Verify the Fill suggestion with a probe, like the JPEG one? **Recommendation:** no in R1 (cost about 0.3 pw, needs the render path); keep "may help" wording; revisit if closed-test users report the hint failing.
- [x] **OQ-6 (non-blocking) Reword `TOO_DEGRADED`.** Today it reads "can't reach", which is not accurate. **Recommendation:** yes, through a FEAT-004 clarification (FR-3).
- [x] **OQ-7 (non-blocking) `closestBytes` for `TOO_DEGRADED`.** Confirm in Stage 6 that it is the size at the floor quality. **Recommendation:** if not, omit the number (AC-1.5) rather than show a wrong one.
- [x] **OQ-8 (non-blocking) Pixel-size and KB advice.** Text only, or computed values? **Recommendation:** text only, with "only if your form allows"; computed values would suggest a change the form may forbid.
- [x] **OQ-9 (non-blocking) Format switch confirmation.** Re-run on one tap, or add a confirm dialog? **Recommendation:** one tap with the caveat on the button and the notice on the result (FR-7); a dialog adds a tap and the notice already protects the user.
- [x] **OQ-10 (non-blocking) Effort.** Accept about 1.2 pw, or trim to about 0.9 pw (Musts only)? **Recommendation:** accept 1.2 pw; trim FR-16 and FR-14 first if the Stage 6 estimate grows.
- [x] **OQ-11 (non-blocking) Photo tip evidence.** The plain-background tip has no research behind it [Hypothesis]. **Recommendation:** keep one tip; test it in the closed test; drop it if it does not help.
- [x] **OQ-12 (non-blocking, before release) Compliance review.** Same review as FEAT-007 OQ-10 (Data safety reading, card-photo reading, local data-protection law for a global launch). **Recommendation:** treat as open until reviewed.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First draft |
| 1.0 | 2026-12-01 | Approved (/approve); open questions closed with their recommendations |
