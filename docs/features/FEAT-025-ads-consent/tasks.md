---
id: FEAT-025-TASKS
title: Ads with consent flow — Implementation Tasks
status: Approved
version: 1.1
updated: 2026-12-05
links: [FEAT-025, FEAT-025-TECH, ADR-008, ADR-001, ADR-006, ADR-007, FEAT-016, FEAT-016-TECH, FEAT-001, FEAT-019, FEAT-026, FEAT-027]
---

# FEAT-025 — Implementation Tasks

Milestone: R1 Phase B (MVP, Should). Work top to bottom, one task at a time.

Sizes are in person-days (each task is one PR, at most about 1.5 d; T01 is the one exception, see there). Module paths follow tech section 2.1: new `lib/features/ads/{domain,data,presentation}`, `test/ads/`, `tool/ads/capture.sh`; changed `lib/features/pick/presentation/pick_view.dart` (and `pick_screen.dart` for the start call), `lib/features/privacy/presentation/privacy_screen.dart`, `lib/di/*`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `pubspec.yaml`, `tool/privacy/reviewed_packages.txt`, `android/app/reviewed_dependencies.txt`, `test/privacy/{whole_tree_scan_test,privacy_copy_test}.dart`, the explainer widget test, `lib/l10n/app_*.arb`, `docs/features/FEAT-016-on-device-privacy/claims.md`.

**Already built, reused, not planned again:** `CheckMergedManifest` and its self-test mutations, the FileProvider checks (FEAT-007, FEAT-016); `checkReviewedDependencies` and `reviewed_packages_test.dart` (FEAT-016 T04, T05); the whole-tree scan and its `exempt` map (FEAT-016 T06); `privacy_copy_test.dart` and the banned list (FEAT-016 T08); `LogSink` / `OutcomeLog` pattern; backup exclusion rules (FEAT-016 T03), so UMP and SDK state is not backed up; `integration_test/{offline_test,app_start_test,pick_share_test,memory_profile_test,memory_preflight_test,decode_matrix}.dart`; the CI `build` and API 28 `emulator` jobs, including the 16 KB alignment step; gen-l10n with six languages; the synthetic fixture generator.

**Decisions used:** PRD 1.0 (OQ-1 = A, other OQs at defaults: OQ-3 P1, OQ-4 (a) with re-ask limit 3, OQ-5, OQ-6 cap plus blocks, OQ-7 R1, OQ-8, OQ-9, OQ-10 hosted URL, OQ-11 accept and record, OQ-13 neutral wording, OQ-14 own 50-word cap); tech 1.0 (OQ-T1 L-B, OQ-T2 (a) CI repository variables, OQ-T3 remove Topics and Attribution, OQ-T4 debug-only overrides); ADR-008 Option A. PRD change requests CR-1 to CR-11 and FEAT-016 change requests F1 to F11 are **not** decided: they are gates D1 and G1 below.

**Test devices:**
- **Local runs and screenshots use the local emulator Medium_Phone_API_36.1 (`-memory 2048`, the 2 GB profile).** Run `adb devices` first; start the emulator only if none is listed; never kill it or reboot it after a run (CLAUDE.md, Budget). Whether this image has Google Play services is checked in T01 (V8, V9) [Hypothesis: it does].
- **API 28 runs only in CI** (likely without Play services [Hypothesis, V9], which gives free "no Play services" coverage, NFR-9). CI costs about 80 min per push to `main`: commit after each task, push only at **P1** (T13) and **P2** (T26). Run `flutter analyze` and `flutter test` locally before each push. Throwaway CI runs are slim, have `timeout-minutes` and bounded waits.
- Files run under `flutter drive` use `testWidgets` only.

**Run rules:**
- Debug, profile and CI builds use the vendor's published sample app and banner IDs only. Real IDs exist only in git-ignored `android/local.properties`, a git-ignored dart-define file and CI repository variables; never in docs, code, logs or the Test record (`[PLACEHOLDER]`). Nobody taps a live ad (FR-37).
- Synthetic images only. Never a real face, signature, document or card.
- Note every emulator setting before changing it (global proxy, airplane mode, Wi-Fi, locale, font scale, TalkBack, rotation) and restore it after; `adb shell settings get global http_proxy` must read `:0` or `null` at the end of every capture run. `adb shell pm clear` between capture states; uninstall the test build after each run.
- Before every screenshot, check the foreground app (`adb shell dumpsys window | grep mCurrentFocus`); capture only ExactSize screens and the vendor consent form over them.

## External input
- **E1 (Product Owner, outside the repo):** an ad network publisher account, the app, one banner unit and the UMP consent message for EEA, UK and Switzerland, all `[PLACEHOLDER]` here. Needed for: a passing local release build once the release-ID check exists (T10), CI repository variables before P1 (T13, OQ-T2 (a)), the vendor-console checklist rows (T22) and the release-candidate capture (release work). Possibly also needed for the consent form to appear at all in debug (T01 checks whether UMP shows a form with the sample app ID). If E1 is not ready at D1, the Product Owner chooses: wait, or approve OQ-T2 (b) (CI-only dummy ID with `exactsize.adsCi=true`) as a tech.md minor change in the same D1 sitting.

## Decision gates
| Gate | Task | Needs from the Product Owner | Passes when | If it fails |
|---|---|---|---|---|
| G0 Spike review | T01 | Read the V1–V14 record. Accept the merged-manifest permission and component list (V2) and the OQ-T3 removals. Where a row failed, choose: V4 → a small Kotlin TCF read (one more scan exemption) or CR-1's "accept limited ads" option; V3 → CR-11, or ADR-008 Option B; V11 → CR-10; V1 or V10 incompatible → ADR-008 Option B (ADR change) | Every V row is recorded with a result; each failed row has a chosen fallback; any tech.md change is proposed | Stop. Propose the tech.md or ADR change. Only T02 may run |
| D1 Change requests | T03 | `/approve FEAT-025` on PRD 1.1 (CR-1 to CR-8, plus CR-10 and CR-11 only if the spike triggered them); `/approve FEAT-016` on its version bump with F1 to F11; state of E1 or the OQ-T2 (b) choice; CR-2 choice (counter or no limit) | Both PRDs are Approved again (or a rejected CR has a named consequence and a tasks.md change) | No task after T03 starts: product code needs an Approved PRD (CLAUDE.md) |
| G1 Design | T14 | Told before any visual work. One lean impeccable pass on Material 3: layout L-B (default) or L-A (triggers CR-9) or L-C; slot, Ads section and Ad choices row; final English copy, including the literal vendor name "Google" and the advertising-ID sentence; the G2 screenshot list | Design reference and acceptance (or named fixes) recorded; if L-A, PRD 1.2 with CR-9 re-approved before T16 | No visible UI work (T15–T20). T22's disclosure research may proceed |
| G2 Screenshots | T20 | Look once at one emulator screenshot per key state from T14 | Accepted, or fixes named and done in T20 | Fixes before T21; a scope change means a PRD change |
| G-final Evidence and CI | T26 | Accept the records (capture, memory, start-up, size, regression, CI) and the open items | Every gate in the next column holds; P2 green; Open items accepted | Any ad request before consent, any app traffic when `adFree` or `unknown`, an ad on a photo screen, user data in a request, a false claim, a crash or an accessibility miss: stop and report. Otherwise the Product Owner may type `/approve FEAT-025 implemented` |

### Change-request schedule
| Item | Gate | Doc changed (version bump, change-log line) | Triggered | Needed before |
|---|---|---|---|---|
| CR-1 refusal from TCF purpose 1 | D1 | FEAT-025 PRD | Always (clarification); the "limited ads" option only if V4 fails and the Product Owner picks it (scope change, major bump) | T09, T12 |
| CR-2 prompt count (0–3) or no limit | D1 | FEAT-025 PRD | Always (a choice) | T12 |
| CR-3 policy link offline behaviour | D1 | FEAT-025 PRD | Always | T19 |
| CR-4 key `adsChoicesNotNeeded` | D1 | FEAT-025 PRD | Always | T15, T19 |
| CR-5 bound on `unknown` | D1 (note only) | None in FEAT-025; goes to the FEAT-026 PRD (follow-up 3) | Always | — (FEAT-025 fails closed, T11) |
| CR-6 `adFree` while the form is open | D1 | FEAT-025 PRD | Always [Hypothesis, V7: form cannot be closed]; dropped if V7 shows a programmatic close | T12 |
| CR-7 warm share-in over the form | D1 | FEAT-025 PRD | Always [Hypothesis, V7]; dropped if V7 shows otherwise | T12, T25 |
| CR-8 `npa` extra allowed | D1 | FEAT-025 PRD | Only if V5 shows the flag travels as an extra | T10, T13 |
| CR-9 empty floor band | G1 | FEAT-025 PRD 1.2 | Only if L-A is chosen | T16, T17 |
| CR-10 ad content excluded from TalkBack | D1 | FEAT-025 PRD | Only if V11 fails | T16 |
| CR-11 "no init call and no traffic" | D1 | FEAT-025 PRD | Only if V3 fails | T07, T22, T23 |
| F1 permission allow-list | D1 | FEAT-016 PRD | Always | T04 |
| F2 component and `queries` allow-lists | D1 | FEAT-016 PRD | Always (receiver, service and `queries` parts are a cut candidate) | T05 |
| F3 named `tools:node="remove"` exception | D1 | FEAT-016 PRD | If V3 or OQ-T3 needs a removal | T05, T07 |
| F4 ads folder scan exemption | D1 | FEAT-016 PRD | Always | T06 |
| F5 reviewed lists | D1 | FEAT-016 PRD | Always | T07 |
| F6 Ads part with own 50-word cap | D1 | FEAT-016 PRD | Always | T15 |
| F7 one link in the explainer | D1 | FEAT-016 PRD | Always | T19 |
| F8 neutral Ad choices message | D1 | FEAT-016 PRD | Always | T15 |
| F9 literal vendor name | D1 | FEAT-016 PRD | Always | T15 |
| F10 claims register, inventory, checklist | D1 | FEAT-016 PRD (and `claims.md` in T22) | Always | T22 |
| F11 offline matrix rows | D1 | FEAT-016 PRD (and `claims.md` in T22) | Always | T22 |

## Tasks

### - [x] FEAT-025-T01 — Stage 7 verification spike (V1–V14) — gate G0
- **Implements:** verification for FR-1, FR-3, FR-4, FR-10, FR-11, FR-16, FR-18, FR-20, FR-23, FR-24, FR-25, FR-33, FR-37, NFR-1, NFR-2, NFR-4, NFR-9 · **ADRs:** ADR-008, ADR-001
- **Depends on:** —
- **Size:** 2.0 d, in two sittings with one record: build side (V1, V2, V3, V6, V10, V13, V14), then run side (V4, V5, V7, V8, V9, V11, V12). The only task above 1.5 d; it merges no code.
- **Scope:** a local throwaway branch with `google_mobile_ads` added and sample IDs only, on the local emulator; each row per tech section 13. Folded-in checks: V7 also records whether UMP shows a form with the sample app ID or needs E1's real app ID plus a test device; V8/V9 record whether the local emulator image has Play services. Vendor documentation is read with generic queries; no product detail, real ID or account data goes into a search or the record.
- **Done when:** one Test record row per V1–V14 (result, and Pass, Fail or the fallback needed); proposed exact pins; the merged release manifest's permissions and components (V2) and the start-up components with their switches (V3) listed; the triggered conditional CRs (CR-1 option, CR-8, CR-10, CR-11) and any tech.md change named; the branch deleted; G0 recorded with the Product Owner's choices.

### - [x] FEAT-025-T02 — Domain: entitlement, consent state, placement and ad gate (may run before G0)
- **Implements:** FR-1 (gate), FR-14 (value list), FR-17 (gate closed), FR-18 (cool-down input), FR-26, FR-27, FR-28 (`unknown` fails closed), FR-36 (`ConsentState`), FR-37 (`idsValid` input) · **ADRs:** ADR-008, ADR-001
- **Depends on:** — (no spike result needed)
- **Size:** 0.5 d
- **Scope:** `lib/features/ads/domain/{ad_free,consent_state,ad_placement,ad_gate}.dart` per tech section 4: `AdFreeState`, `AdFreeEntitlement`, `AlwaysNotAdFree`, `ConsentState`, `enum AdPlacement { pick }`, `mayRequestAd`. Pure Dart (`dart:async` only). Nothing imports it yet; no DI registration; no `pubspec.yaml` change. `test/ads/ad_gate_test.dart`: the full truth table (true only for `notAdFree` + `obtained|notRequired` + `sdkReady` + `placementActive` + `cooledDown` + `idsValid`); `AlwaysNotAdFree` current value and stream; `AdPlacement.values` equals `{pick}` with the PRD section 8 message.
- **Done when:** the tests pass; `flutter analyze` is clean; the FEAT-016 whole-tree scan passes with its `exempt` map still empty.

### - [x] FEAT-025-T03 — PRD 1.1 and FEAT-016 change requests F1–F11 — gate D1
- **Implements:** document prerequisites for FR-4, FR-5, FR-7, FR-10, FR-22, FR-23, FR-24, FR-25, FR-31, FR-32, FR-35, AC-2.5, AC-5.1 · **ADRs:** ADR-008
- **Depends on:** T01 (G0)
- **Size:** 0.25 d (not in tech section 12.4)
- **Scope:** docs only, per the change-request schedule.
  - FEAT-025 `prd.md`: version 1.1 (2.0 if the Product Owner takes CR-1's limited-ads option), status `Under Discussion`, Change log line; edits for CR-1, CR-2 (as chosen), CR-3, CR-4, CR-6, CR-7, and CR-8, CR-10, CR-11 only if triggered at G0. CR-5 changes no FEAT-025 text; it is noted for the FEAT-026 PRD. CR-9 waits for G1.
  - FEAT-016 `prd.md`: version bump (minor for F6–F9; F1–F3 widen what FEAT-016 promises, so the Product Owner decides minor or major), status `Under Discussion`, one Change log line per F1–F11 (tech section 12.3), the F3 named-removal list from V3 and OQ-T3. `claims.md` is edited in T22, not here.
  - tech.md only if G0 asked for a change (and the OQ-T2 (b) change if chosen for E1).
  - Tell the Product Owner. Only `/approve` sets a status back to Approved.
- **Done when:** the diffs touch only the listed requirements, version, status and Change log; both re-approvals (or rejections with a named consequence and a proposed tasks.md change) are in the Test record; E1 state or the OQ-T2 (b) decision is recorded; D1 recorded.

### - [x] FEAT-025-T04 — Manifest gate: permission allow-list widened (F1)
- **Implements:** FR-23, FR-6, NFR-7 · **ADRs:** ADR-008
- **Depends on:** T03 (D1)
- **Size:** 0.5 d
- **Scope:** `android/app/build.gradle.kts` `CheckMergedManifest`: move INTERNET, ACCESS_NETWORK_STATE and AD_ID (plus V2 findings accepted at D1) from the network list to the reviewed allow-list, a note each; banned set gains ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION, ACCESS_BACKGROUND_LOCATION, READ_PHONE_STATE, QUERY_ALL_PACKAGES and contacts, beside the existing camera, media and storage bans; replace the "INTERNET added", "ACCESS_NETWORK_STATE" and "AD_ID added" mutations with ACCESS_FINE_LOCATION, READ_PHONE_STATE and QUERY_ALL_PACKAGES mutations; keep the unknown-permission mutation. Messages keep the FEAT-016 FR-12 pointer.
- **Done when:** a local release build (no SDK yet) passes and writes the marker; each new mutation fails naming the permission and passes once removed; the other existing mutations still pass.

### - [x] FEAT-025-T05 — Manifest gate: components, `queries` and named removals (F2, F3)
- **Implements:** FR-23, FR-25, NFR-7 · **ADRs:** ADR-008, ADR-006, ADR-007
- **Depends on:** T04
- **Size:** 0.5 d (cut candidate: the receiver, service and `queries` lists, replaced by a manual checklist row in T22, saves about 0.25–0.5 d)
- **Scope:** allow-lists with a note per entry for providers, receivers, services and `queries` intents: today's merged entries plus the V2 entries accepted at D1. FileProvider authority rules unchanged (ADR-006, ADR-007). F3: `tools:node="remove"` passes only for names on a named list (V3, OQ-T3); any other removal fails. Mutations: unknown provider, unknown `queries` intent, exported receiver, unlisted removal.
- **Done when:** the release build passes; each mutation fails naming the entry and passes once removed; the FEAT-007 FileProvider mutations still fail as before.

### - [x] FEAT-025-T06 — Source scan: ads folder exemption (F4)
- **Implements:** FR-24, NFR-7 · **ADRs:** —
- **Depends on:** T02, T03 (D1)
- **Size:** 0.25 d
- **Scope:** `test/privacy/whole_tree_scan_test.dart`: the `exempt` map gains the folder key `lib/features/ads/` (prefix match) with the reason "FEAT-025 FR-24; FEAT-016 change log F4"; `exemptProblems` checks the folder exists; temp-dir self-test: a file under the exempt folder is skipped, a sibling `features/adsx/` and `features/pick/` file still hits. The `GeneratedPluginRegistrant.java` exemption, if V13 needs it, lands in T07 with the plugin.
- **Done when:** the scan passes on the tree; the self-test rows pass; a planted `HttpClient()` in a temp sibling folder gives exactly one hit.

### - [x] FEAT-025-T07 — SDK in the build: pins, Gradle block, app ID, start-up overrides, reviewed lists (F5)
- **Implements:** FR-33, FR-23, FR-24, FR-25, FR-37 (app ID placeholder), NFR-7, NFR-9 · **ADRs:** ADR-008, ADR-001
- **Depends on:** T04, T05, T06
- **Size:** 1.0 d
- **Scope:** `pubspec.yaml`: `google_mobile_ads` and `url_launcher` exact pins (V1, V14). One `// FEAT-025 ads` block in `build.gradle.kts`: `manifestPlaceholders["adsAppId"]` per build type (debug and profile: the sample app ID; release: the Gradle property `exactsize.adsAppId` from git-ignored `local.properties`, never committed). `AndroidManifest.xml`: the app-ID `meta-data` with `${adsAppId}`, the V3 start-up overrides (vendor flag or named removal under F3), the OQ-T3 removals. `reviewed_packages.txt` and `reviewed_dependencies.txt`: new entries with `network / data / permissions` notes, bootstrapped from the test and task output (V13); the "network: none" header line reworded (F5). `GeneratedPluginRegistrant.java` exemption with a reason only if V13 found a hit. No Dart file imports the SDK yet.
- **Done when:** `flutter test` is green (reviewed packages, scan); a local release build passes both FEAT-016 gates and writes both markers; `aapt2 dump permissions` on the release APK equals the set approved at D1; the merged manifest shows each V3 override; a debug build on the local emulator starts and the pick screen works with no crash (SDK not initialised).

### - [x] FEAT-025-T08 — `AdsPlatform` seam, fake, outcome log and DI defaults
- **Implements:** FR-26, FR-29 (never-throws contract), FR-30, NFR-11 · **ADRs:** ADR-008, ADR-001
- **Depends on:** T02, T03 (D1)
- **Size:** 0.25 d
- **Scope:** `data/ads_platform.dart` (methods and enum results per tech section 3, timeout documented); a fake in `test/ads/`; `data/ads_outcome_log.dart` with the tech section 4 codes through the `LogSink` pattern; `data/ads_module.dart` registering `AlwaysNotAdFree` as the default `AdFreeEntitlement`, plus a debug-only entitlement override (`adFree` / `unknown`) from a dart-define compiled only under `!kReleaseMode` (OQ-T4; used by capture S5, S6); regenerated `injection.config.dart`.
- **Done when:** a log test asserts every code line matches `^exactsize\.ads outcome=[A-Z_]+$`; a DI test resolves `AlwaysNotAdFree` by default and applies the override only outside release; `flutter analyze` is clean.

### - [x] FEAT-025-T09 — `GmaAdsPlatform`, `TcfReader` and the consent mapping
- **Implements:** FR-1, FR-2, FR-4, FR-6, FR-29, NFR-9 · **ADRs:** ADR-008
- **Depends on:** T07, T08
- **Size:** 0.75 d
- **Scope:** `data/gma_ads_platform.dart`: every `AdsPlatform` method on `google_mobile_ads` and UMP, each in try, a 10 s timeout and an enum result, no exception text kept; UMP debug geography and test-device hash from dart-defines, only under `!kReleaseMode` (OQ-T4). `data/tcf_reader.dart` through `jni`, reading only `IABTCF_gdprApplies` and `IABTCF_PurposeConsents` (or the G0 fallback). The tech section 5.2 mapping as one function.
- **Done when:** the mapping table (all six rows, including missing and unreadable keys → `refused`) passes in `ad_gate_test.dart` with a fake `TcfReader`; a fake-backed test shows a throwing and a hanging call return the failure enum within the timeout; on the local emulator (debug, sample IDs, EEA debug geography) "Do not consent" maps to `refused` and "Consent" to `obtained` (Test record row).

### - [x] FEAT-025-T10 — Request builder, audience policy, `AdUnits` and the ID build check
- **Implements:** FR-11, FR-12, FR-21, FR-22, FR-37, NFR-6, NFR-10 · **ADRs:** ADR-008
- **Depends on:** T07, T08
- **Size:** 0.5 d
- **Scope:** `data/ad_request.dart`: `buildAdRequest()` (non-personalised flag only, in the form V5 found; CR-8) and `audiencePolicy()` (rating cap G [Assumption, OQ-6], child and under-age tags unspecified), both without parameters. `data/ad_units.dart`: app and banner IDs per build mode, `valid()`. Gradle rule in the FEAT-025 block (tech section 7.3): release fails when the merged `APPLICATION_ID` is missing, `[PLACEHOLDER]` or has the sample prefix, or when the decoded dart-defines banner ID is empty or a sample; debug fails when the app ID is not the sample. Release banner ID from a git-ignored define file.
- **Done when:** `test/ads/ad_units_test.dart` covers the four combinations; a request inspection test shows empty keywords, content URL, neighbouring URLs and custom targeting, extras at most the non-personalised key, rating cap G and unspecified tags; the Gradle self-test mutations (release with the sample ID, with `[PLACEHOLDER]`, with an empty banner ID; debug with a non-sample ID) each fail with the PRD section 8 message; a local release build with E1's IDs passes (or the OQ-T2 (b) path chosen at D1).

### - [x] FEAT-025-T11 — `AdsController` core
- **Implements:** FR-1, FR-2, FR-25, FR-26, FR-27, FR-28, FR-29, FR-30, FR-36, NFR-3, NFR-12 · **ADRs:** ADR-008, ADR-001
- **Depends on:** T09, T10
- **Size:** 1.0 d
- **Scope:** `presentation/ads_controller.dart` (Riverpod) per tech section 2.2: `start()` is called once from a post-frame callback (wired in T17); wait while `unknown`; stop at `adFree`; a stream error becomes `unknown`; `refreshConsent()` at most once per process; mapping; `initialize()` once, only after consent allows, with `audiencePolicy()`; `AdsStatus`; read-only `consentStateProvider`. No ad code in `main()`; no FEAT-025 timeout on `unknown` (CR-5).
- **Done when:** `test/ads/ads_controller_test.dart` passes: call order; one refresh across rebuilds; zero platform calls for `unknown` and `adFree`; stream error → `unknown`; `adFree` mid-session → no further request; refund to `notAdFree` → normal rules; a throwing or hanging platform leaves a safe status and logs an enum only.

### - [x] FEAT-025-T12 — Consent form timing, dismissal, withdrawal and frequency cap
- **Implements:** FR-3, FR-4, FR-5, FR-8, FR-18, NFR-3 · **ADRs:** ADR-008
- **Depends on:** T11
- **Size:** 0.5 d (cut candidate: the prompt counter, CR-2 alternative, saves 0.25 d)
- **Scope:** the form is requested only after the pick placement reports active, current, resumed and settled for 1 s [Assumption] (signal used by `AdSlot` in T16); `dismissedThisSession`; re-ask limit 3 through `data/prompt_counter.dart` (one integer in an app-private file) if CR-2 was accepted, else re-ask each cold start; `adFree` while the form is open → its result is ignored (CR-6); `openAdChoices()` → `showPrivacyOptions()`, status re-read, failure → `OPTIONS_FAILED`; last request time per placement in memory, 30 s [Assumption].
- **Done when:** tests pass: no form while inactive, pushed, opening or before 1 s; Back → no reopen this session; the counter stops at 3 (if built); withdrawal → ads no longer allowed; options failure → `OPTIONS_FAILED`; a second request inside 30 s is refused, after 30 s allowed (fake clock).

### - [x] FEAT-025-T13 — Ads isolation test and CI push P1
- **Implements:** FR-5, FR-6, FR-19, FR-22, FR-30, FR-36, FR-37 (CI), NFR-6, NFR-7, NFR-9, NFR-11 · **ADRs:** ADR-008
- **Depends on:** T12; E1 or OQ-T2 (b) for CI's release build
- **Size:** 0.5 d
- **Scope:** `test/ads/ads_isolation_test.dart` per tech sections 7.2 and 8.1: import allow-list of the ads folder; allowed importers of it; `google_mobile_ads` only in `gma_ads_platform.dart` and `ad_request.dart`, `url_launcher` only in `ads_section.dart`, `jni` only in `tcf_reader.dart`; banned tokens (`InterstitialAd`, `AppOpenAd`, `RewardedAd`, `RewardedInterstitialAd`, `NativeAd`, `Locale`, `localeName`, `TelephonyManager`, location, `WebView`, `print`, `debugPrint`, analytics packages, `dart:io` outside `prompt_counter.dart`); `AdRequest(` and `RequestConfiguration(` only in `ad_request.dart`; debug settings only under `!kReleaseMode`. Planted-violation self-tests on temp copies. Then push **P1**.
- **Done when:** the test passes and each planted violation fails with the PRD section 8 message; P1 CI is green: FEAT-016 gate markers, the release-ID check with CI variables, the 16 KB alignment step with the SDK's native libraries (V10), the API 28 bundle with the ads build (NFR-9); the CI time against the last green run is recorded.

### - [x] FEAT-025-T14 — Design pass: pick layout, `AdSlot`, Ads section, Ad choices row — gate G1
- **Implements:** prerequisite for FR-7, FR-16, FR-17, FR-32, AC-2.1, AC-2.5, NFR-4 · **ADRs:** ADR-001
- **Depends on:** T13
- **Size:** 0.25 d (developer side; the Product Owner's time is not counted)
- **Scope:** **Stop and tell the Product Owner before any visual work.** One short impeccable pass on Material 3 and the existing theme; no image comps, no reviewer subagents, one round. Inputs: tech section 2.3 (L-B default, L-A, L-C), the FEAT-001 G3 pick design, FEAT-016's explainer, the tech section 8.4 English drafts. Decide: viewport-share gaps; slot gap 16 dp inside `SafeArea`; Ads section after part (f) with heading, body, Ad choices row (at least 48 dp), policy link and the neutral message as a `SnackBar`. Define the G2 screenshot list (proposed: pick collapsed; pick with the sample banner; consent form over pick, EEA debug; explainer Ads section `notAdFree`; Ads section `adFree`; ar at 200% on 360x640).
- **Done when:** the design reference (synthetic content only) and its date are in the PR and `docs/CHANGELOG.md`; the Product Owner's acceptance of the layout and the English copy (including "Google" and the advertising-ID sentence matched to V2), or named fixes, is recorded; if L-A, PRD 1.2 with CR-9 is re-approved before T16; G1 recorded.

### - [x] FEAT-025-T15 — English strings and copy-test changes (F6, F8, F9)
- **Implements:** FR-9, FR-32, FR-35, NFR-5, NFR-8 · **ADRs:** —
- **Depends on:** T14 (G1)
- **Size:** 0.5 d
- **Scope:** `lib/l10n/app_en.arb` only: `privacyAdsTitle`, `privacyAds`, `adsChoices`, `adsChoicesNotNeeded` (CR-4), `adsRemoved`, `adsChoicesUnavailable`, `adsPolicyLink`, `adsSlotLabel`, with `@description` naming C-IDs or "vendor disclosure row"; no ICU placeholders. `privacy_copy_test.dart` per F6 (`privacyAds` outside `isPartBody`, its own 50-word cap, key count updated, banned-phrase, 20-word and placeholder checks over `ads*` keys), F8 (comment for `adsChoicesUnavailable`), F9 (literal vendor name; `{` still checked). The five other ARBs wait for T21 (do not release in between).
- **Done when:** `flutter gen-l10n` passes; the copy test passes; a planted "no data collected" in an `ads*` key and a 21-word sentence each fail; the Ads part is at most 50 English words.

### - [x] FEAT-025-T16 — `AdSlot` widget
- **Implements:** FR-8, FR-14, FR-16, FR-17, FR-18, FR-19, FR-20, FR-28, NFR-4 · **ADRs:** ADR-008, ADR-001
- **Depends on:** T12, T15
- **Size:** 1.0 d
- **Scope:** `presentation/ad_slot.dart` `AdSlot(placement, active)`: one anchored adaptive `BannerAd` per visit through `AdsPlatform.loadBanner`, only when `mayRequestAd`; zero size until loaded, then 16 dp gap plus banner; `SizedBox.shrink()` on failure, timeout, gate closed, `adFree` or open keyboard; dispose on `active` false, route not current, `inactive/hidden/paused`, or a status that no longer allows ads; a late load is disposed and attached nowhere; `Semantics(container: true, label: adsSlotLabel)` (or `ExcludeSemantics` content if CR-10); reports the settle signal to the controller.
- **Done when:** `test/ads/ad_slot_test.dart` passes with a fake banner that records `dispose()`: zero height per collapse cause; release on every trigger; late load dropped; `adFree` emit and withdrawal → no `AdWidget` after `pump(1 s)`; one load per visit and none inside 30 s; semantics label once; zero size with a bottom view inset.

### - [x] FEAT-025-T17 — Pick layout L-B and `AdSlot` wiring
- **Implements:** FR-3, FR-14, FR-16, FR-29, AC-2.1, NFR-4 · **ADRs:** ADR-001
- **Depends on:** T16
- **Size:** 0.5 d
- **Scope:** `pick_view.dart` per the G1 layout; `AdSlot(placement: AdPlacement.pick, active: phase == idle)` inside `SafeArea`; `PickScreen` calls `AdsController.start()` from a post-frame callback of the first frame; nothing awaits it.
- **Done when:** a rect test shows every button, the plaque and the privacy entry at the same `getRect` before and after a fake load at 360x640 and 411x891, text scale 1.0 and 2.0, scroll offset 0; existing pick, share-in and FEAT-016 explainer tests pass; `app_start_test` passes on the local emulator.

### - [x] FEAT-025-T18 — Placement and photo-screen tests
- **Implements:** FR-14, FR-15, NFR-7 · **ADRs:** —
- **Depends on:** T17
- **Size:** 0.25 d
- **Scope:** `test/ads/placement_test.dart` (source scan: `AdSlot(` only in `pick_view.dart`, mapped to `AdPlacement.pick`); `test/ads/no_ad_on_photo_screens_test.dart` per tech section 8, FR-15 row (crop, result running, failure, check and export, target, explainer, an error booth, each with a synthetic photo; a route pushed over pick with `skipOffstage: false`). FEAT-026 screens are added when they exist.
- **Done when:** both pass; a planted `AdSlot(` in a temp copy of the crop screen fails with the PRD section 8 message.

### - [x] FEAT-025-T19 — Ads section, Ad choices row and policy link (F7)
- **Implements:** FR-7, FR-8, FR-9, FR-10, FR-27, FR-32, NFR-4, NFR-5 · **ADRs:** ADR-008
- **Depends on:** T15, T18
- **Size:** 0.75 d
- **Scope:** `presentation/ads_section.dart`: title and body; Ad choices row → `openAdChoices()`, or `adsChoicesNotNeeded` when no options form is required (CR-4), `adsRemoved` when `adFree`, the neutral message on `unknown` or failure; policy link with `launchUrl` (external) on tap only, https constant `[PLACEHOLDER]`, neutral message when `launchUrl` returns false (CR-3). `privacy_screen.dart` appends `AdsSection()` after part (f). Explainer widget test per F7: the "no link" assertion covers parts (a)–(f) only.
- **Done when:** `test/ads/ads_section_test.dart` passes: text per entitlement state; options failure and `launchUrl` false each show the `SnackBar`; row at least 48 dp; Ad choices reached in at most 3 taps from app start; ar RTL at 200% on 360x640 with no clipping and semantics in reading order; the URL constant is https; FEAT-016 explainer tests pass.

### - [x] FEAT-025-T20 — Emulator screenshots — gate G2
- **Implements:** NFR-4, FR-7, FR-16, AC-2.1, AC-9.2 · **ADRs:** —
- **Depends on:** T19
- **Size:** 0.25 d
- **Scope:** local emulator, profile build, sample IDs, debug geography and entitlement override as needed; one screenshot per state from T14; foreground app checked before each; settings restored; build uninstalled.
- **Done when:** the Product Owner has seen the screenshots once and accepted them or named fixes, which are done here; G2 recorded. Until T21 the ar shot shows English ads text; that is expected.

### - [x] FEAT-025-T21 — Translate ads strings (es, pt, hi, id, ar) — Product Owner runs `/l10n-translate`
- **Implements:** FR-35, FR-32, NFR-5, AC-9.1 · **ADRs:** —
- **Depends on:** T20 (G2; strings final)
- **Size:** 0.5 d
- **Scope:** the Product Owner types `/l10n-translate <lang>` for es (es-419), pt (pt-BR), hi, id and ar (MSA, Western digits 0-9), one language at a time, vendored `localize-*` skills only. The 8 keys from T15. Reviewer brief: the FEAT-016 FR-5 banned list, "claims stay scoped to ExactSize", "Google" stays literal, consent and ads wording short and plain. Only app strings go to the model. Status `AI-reviewed only`; never "native-quality" or "native-reviewed". Then add the presence-in-six-locales check for `ads*` keys to `privacy_copy_test.dart`.
- **Done when:** five ARBs contain the 8 keys; `untranslated_messages.json` has no FEAT-025 key; `docs/l10n/ai-review-log.md` has one entry per language, status `AI-reviewed only`; the copy tests and the T19 200% and RTL test pass in every locale.

### - [x] FEAT-025-T22 — `claims.md`, Data safety draft and release checklist (F10, F11)
- **Implements:** FR-13, FR-31, FR-34, FR-11 (C14), FR-18 and FR-21 (console rows), NFR-8 · **ADRs:** ADR-008
- **Depends on:** T07, T21
- **Size:** 0.5 d
- **Scope:** `docs/features/FEAT-016-on-device-privacy/claims.md` through the FEAT-016 FR-12 procedure: C6 and C7 false for the ads build; C1 and C5 qualified; C12–C16 with check types (C16 per CR-11 if triggered; with T23 cut, a device check type points to the release-checklist capture and stays pending until it runs); inventory ads column and a Data safety draft from the pinned vendor disclosure (unconfirmed rows `[PLACEHOLDER]`); permission table equal to T07's `aapt2` output. Release checklist rows: FR-13 (target audience without an under-13 group, "contains ads", AD_ID declaration matched to the merged manifest, OQ-1 = A, 2026-12-04); FR-34 (Data safety from the disclosure, policy URL `[PLACEHOLDER]`, capture S1–S7 on the release candidate, six form languages, OQ-15 result or waiver); vendor console (non-personalised only, rating cap, OQ-6 blocked categories, banner refresh off, UMP message for EEA, UK, Switzerland); Android vitals after launch; T05 manual row if the F2 cut was taken. F11 offline matrix rows.
- **Done when:** every `ads*` key's register IDs exist; every C-ID has a check type; no row says "no data collected"; the permission table equals T07's output; the register-ID check in `privacy_copy_test.dart` passes; `[PLACEHOLDER]` only.

### - [ ] FEAT-025-T23 — Network capture script and S1–S7 on the emulator — **Cut** (Product Owner, 2026-12-05)
- **Cut:** the Product Owner cut this task on 2026-12-05 after being told the Effort section marks it "no cut" because it carries the privacy promise. Nothing below is built or run. What still covers its checks: the ad-gate host tests (T11: `unknown` and `adFree` make zero platform calls; `required` and refused consent never initialise the SDK) and the release-checklist real-phone capture on the release build (T22, needs E1), which now carries the only device evidence for S1, S2 and S5. [Hypothesis] Until that release check runs, a vendor SDK that sends traffic on its own (outside our calls) would go unseen.
- **Implements:** FR-25, FR-2, FR-4, FR-34, AC-8.4, NFR-3, NFR-6, NFR-12 · **ADRs:** ADR-008
- **Depends on:** T19
- **Size:** 1.0 d (cut candidate on the release-candidate run, see Effort)
- **Scope:** `tool/ads/capture.sh` per tech section 8.2: global proxy to a host-side pass-through logger (host names only; no TLS interception, no CA, no payload), per-UID bytes from `dumpsys netstats detail` before and after, proxy reset at the end; a "refuse" mode for the unreachable-vendor row in T25. Run S1–S7 with a debug build and sample IDs; `pm clear` between states; host names classed "CMP" or "ad"; the limits text (Play services UID, no payload inspection) in each record. The release-candidate run on a real phone with the release build is a release-checklist row (T22; needs E1).
- **Done when:** S1–S7 rows recorded with host classes and byte counts; S1 and S2 show zero ad hosts; S5 and S6 show zero CMP and ad hosts and zero app-UID bytes over a cold start and 60 s idle; S7 zero bytes; the proxy reads `:0` or `null`; the emulator is still running.

### - [ ] FEAT-025-T24 — Memory, start-up and size records — **Cut** (Product Owner, 2026-12-05)
- **Cut:** the Product Owner cut this task on 2026-12-05. Nothing below is run. What remains: spike V12 (SDK initialise after the first frame, 1.65–1.98 s, asynchronous, no skipped frames or Davey reports, real phone), V10 (release APK +4.78 MB, 3 ABIs) and the API 28 CI bundle with the ads build (T13). NFR-1 (start-up delta at most 300 ms) and NFR-2 (memory with a banner loaded and released) have no measured record: [Hypothesis] both hold, unverified.
- **Implements:** NFR-1, NFR-2, FR-20 · **ADRs:** —
- **Depends on:** T17
- **Size:** 0.75 d
- **Scope:** on the local emulator (2 GB, Play services): `memory_profile_test`, `memory_preflight_test`, `decode_matrix` and the FEAT-004 compression matrix after a banner was loaded and released on the pick screen (a test-harness-only hook, sample IDs); start-up (time to first frame and to an interactive pick screen) 5 runs each, ads build (`notAdFree`, consent obtained) against the `adFree` override; APK size difference with `--analyze-size`. One record table per tech section 8.3.
- **Done when:** the matrices pass, with peak RSS compared with the last FEAT-002 and FEAT-004 records; the start-up delta is at most 300 ms, or the miss is reported to the Product Owner as an NFR-1 decision; the size difference is recorded.

### - [x] FEAT-025-T25 — Core-flow regression, share-in, TalkBack and form languages
- **Implements:** FR-3, FR-29, NFR-3, NFR-4, NFR-5, NFR-9, AC-6.1, AC-6.2, AC-6.3, AC-9.3 · **ADRs:** ADR-008
- **Depends on:** T21 (T23 cut, 1.1)
- **Size:** 0.75 d
- **Scope:** local emulator, debug build, sample IDs. Airplane mode cold start (offline checked with `ping` first) through pick, target, crop, compress, check, Save and Share: no ad- or consent-related wait, error or message; `offline_test.dart` unchanged with the ads build; vendor unreachable: covered by T11's timeout and failure tests only (T23 and its refuse mode cut, 1.1), recorded as a known limit; SDK failure covered by T11 tests and the API 28 run in T26; `pick_share_test` with EEA debug geography, cold and warm (CR-7 limit recorded); TalkBack on the slot and the vendor form if the image has TalkBack, else semantics tests plus a recorded gap; consent form language in each of the six locales (vendor text or English fallback) recorded for OQ-11.
- **Done when:** every row passes or is recorded as an accepted known limit; settings restored; build uninstalled.

### - [x] FEAT-025-T26 — CI push P2 and run record — gate G-final
- **Implements:** FR-37, NFR-9, and the evidence for all rows · **ADRs:** —
- **Depends on:** T22, T25 (T24 cut, 1.1)
- **Size:** 0.5 d
- **Scope:** local `flutter analyze` and `flutter test`; push **P2**. Record: build job (FEAT-016 gate markers, release-ID check, 16 KB alignment), API 28 emulator job (bundle and offline step with the ads build; ads silent without Play services), CI time against the last green run. Open items updated.
- **Done when:** P2 CI is green and recorded; the Test record holds T01–T25 rows; G-final recorded with the Product Owner's acceptance of the Open items. The feature may then go to Implemented through the Product Owner's `/approve`.

## Effort reconciliation
| Tech section 12.4 line | Tech days | Tasks | Task days |
|---|---|---|---|
| Stage 7 spike V1–V14, G0 | 2.0 | T01 | 2.0 |
| FEAT-016 gate changes F1–F4 | 1.25 | T04, T05, T06 | 1.25 |
| Reviewed lists bootstrap F5 | 0.75 | T07 (lists part) | 0.75 |
| Domain, seam, `GmaAdsPlatform`, `TcfReader`, builder, `AdUnits`, ID check | 2.0 | T02, T07 (build part), T08, T09, T10 | 2.25 |
| `AdsController` | 1.5 | T11, T12 | 1.5 |
| Isolation, placement and FR-15 tests | 0.75 | T13, T18 | 0.75 |
| Impeccable design pass | 0.5 | T14, T20 | 0.5 |
| `AdSlot` and pick layout | 1.5 | T16, T17 | 1.5 |
| `AdsSection` | 0.75 | T19 | 0.75 |
| English strings and copy tests F6–F9 | 0.5 | T15 | 0.5 |
| Translations | 0.5 | T21 | 0.5 |
| `claims.md`, Data safety draft, checklist | 0.5 | T22 | 0.5 |
| Network capture | 1.0 | T23 (cut in 1.1) | 0 |
| Memory, start-up, size | 0.75 | T24 (cut in 1.1) | 0 |
| Core-flow regression, TalkBack, form languages | 0.75 | T25 | 0.75 |
| CI round trips and buffer | 0.5 | T13 (P1 inside), T26 | 0.5 |
| Not in tech | — | T03 (D1 documents) | 0.25 |
| **Total** | **15.5 d ≈ 3.1 pw** | **26 tasks (T23, T24 cut)** | **14.25 d ≈ 2.9 pw** |

The 0.5 d above tech is T03 and the split of the seam work into four PRs. Not counted: the Product Owner's review time at G0, D1, G1, G2 and G-final, and a CR-9 re-approval if L-A is chosen.

**Cut candidates** (each needs the Product Owner's agreement, from tech section 12.4): the prompt counter (T12, CR-2 alternative, −0.25 d); the F2 receiver, service and `queries` allow-lists replaced by a manual checklist row (T05, −0.25 to −0.5 d); the release-candidate real-phone capture limited to S1, S2 and S5 (release checklist, −0.25 d). No cut in T01, T09–T13, T18 or T23: they carry the privacy promise. (1.1: the Product Owner cut T23 anyway on 2026-12-05; see its task entry.)

## Traceability
T23 and T24 are cut (1.1): rows that list T23 rely on the other tasks named and on the release-checklist real-phone capture (T22); NFR-1 and NFR-2 have no measured record (see T24).

| Requirement | Tasks | Notes |
|---|---|---|
| FR-1 | T01, T02, T09, T11 | V1 certified CMP; gate table |
| FR-2 | T09, T11, T23 | Once per process; offline row S7 |
| FR-3 | T12, T17, T25 | 1 s settle; share-in cold and warm |
| FR-4 | T03, T09, T12, T23 | CR-1; capture S2 |
| FR-5 | T03, T12, T13 | CR-2; `dart:io` only in the counter |
| FR-6 | T04, T13 | Location and phone bans; token ban |
| FR-7 | T14, T19 | ≤ 3 taps, 48 dp |
| FR-8 | T12, T16, T19 | Removal within 1 s |
| FR-9 | T03, T15, T19 | F8 |
| FR-10 | T03, T19, T22 | CR-3; URL `[PLACEHOLDER]` checklist row |
| FR-11 | T10, T22 | Request inspection; C14 |
| FR-12 | T10 | One `audiencePolicy()` |
| FR-13 | T22 | Release checklist |
| FR-14 | T02, T16, T18 | Fixed set; source scan |
| FR-15 | T18 | Synthetic photo per route |
| FR-16 | T14, T16, T17 | Rect test, L-B |
| FR-17 | T02, T16 | Zero height per cause |
| FR-18 | T01, T12, T16, T22 | V5 refresh off; console row |
| FR-19 | T13, T16 | Format token ban; banner only |
| FR-20 | T01, T16, T24 | V11; release triggers; memory |
| FR-21 | T10, T22 | Rating cap; console categories |
| FR-22 | T10, T13 | Field inspection; imports |
| FR-23 | T01, T04, T05, T07 | V2; F1, F2 |
| FR-24 | T06, T07 | F4; one Gradle block |
| FR-25 | T01, T05, T07, T11, T23 | V3; S1, S5, S6 |
| FR-26 | T02, T08, T11 | `AlwaysNotAdFree` default |
| FR-27 | T02, T11, T19 | Per-state tests; row text |
| FR-28 | T02, T11, T16 | Error → `unknown` |
| FR-29 | T08, T09, T11, T17, T25 | Post-frame start; guards |
| FR-30 | T08, T13 | Enum lines; debug flags |
| FR-31 | T22 | F10 |
| FR-32 | T15, T19, T21 | Own 50-word cap (F6) |
| FR-33 | T07 | Exact pins, list notes |
| FR-34 | T22, T23 | Checklist; capture record |
| FR-35 | T15, T21 | `AI-reviewed only` |
| FR-36 | T02, T11, T13 | `consentStateProvider`; analytics ban |
| FR-37 | T07, T10, T13, T26 | Gradle check, run-time gate, CI |
| NFR-1 | T01, T24 | V12 baseline; 300 ms budget |
| NFR-2 | T24 | Matrices after load and release |
| NFR-3 | T11, T12, T23, T25 | Silent degradation |
| NFR-4 | T14, T16, T17, T19, T20, T25 | TalkBack per Open items 3 |
| NFR-5 | T15, T19, T21, T25 | Form languages recorded |
| NFR-6 | T10, T13, T23 | Static tests and capture |
| NFR-7 | T04, T05, T06, T07, T13, T18 | Gates, pins, one folder |
| NFR-8 | T15, T22 | C-IDs in `@description` |
| NFR-9 | T01, T09, T13, T26 | API 28 without Play services |
| NFR-10 | T01, T10, T23, T24 | Sample IDs, synthetic fixtures |
| NFR-11 | T08, T13 | One seam, one folder |
| NFR-12 | T11, T23 | Mid-session limit, Open items 5 |

Every FR-1 to FR-37 and NFR-1 to NFR-12 is traced.

**Not covered by a task (release work for the Product Owner, rows in `claims.md`):** the OQ-15 combined compliance review (children under OQ-1 A, consent proof, regional laws, Data safety reading, advertising-ID declaration, payout and tax, PCI "opaque image" reading); filling the Play Console declarations and Data safety form; the privacy policy text and URL `[PLACEHOLDER]`; vendor-console setup (E1); the release-candidate capture on a real phone; Android vitals and the revenue baseline after launch.

## Open items
Status at G-final (2026-12-05):
1. **E1 publisher account:** closed. The ad network app and banner unit exist; real IDs are only in git-ignored local files and CI variables; P1 and P2 release builds pass `checkAdIdsRelease`.
2. **FEAT-016 status:** PRD 2.0 approved at D1 (2026-12-05). Whether it returns to Implemented is the Product Owner's call (`/approve FEAT-016 implemented`).
3. **TalkBack:** not checked on a device (T25 marked done without the runs). AC-2.5 rests on the semantics tests (T16, T19); the vendor form's TalkBack is an unverified gap.
4. **Capture limits:** T23 was cut, so there is no capture record yet. The release-checklist capture (S1, S2, S5, S6, S7 on a real phone with the release build) is the only planned device evidence for C12 and C16; it cannot see the Play services process or payloads.
5. **NFR-12 mid-session:** unchanged; holds from the next cold start after a purchase (FEAT-026).
6. **FEAT-001 G3 look:** covered by the G1 and G2 acceptances.
7. **NFR-1 start-up and NFR-2 memory:** unmeasured (T24 cut); only spike V12 and V10 evidence.
8. **Privacy policy page:** the app links to `https://www.trinomiallabs.com/exact-size-privacy-policy`, which is not live yet. A draft text is in `docs/legal/privacy-policy.md` (placeholders for entity, email, date). Release is blocked until the page serves the policy (claims.md section 6).
9. **Data safety and vendor console:** the claims.md ads inventory column is a [Hypothesis] draft until checked against the vendor disclosure; vendor-console settings (non-personalised only, rating G, blocked categories, refresh off, UMP message for EEA, UK, Switzerland) and the Play Console declarations are release-checklist rows, not yet done.
10. **FEAT-026 dependency:** the entitlement is `AlwaysNotAdFree` until FEAT-026 ships; C16 and the `adsRemoved` text depend on it, and its "on this phone" wording waits for FEAT-026's restore decision.
11. **Translations:** all five languages are `AI-reviewed only`; no native speaker has read the ads strings.
12. **Release signing key and the OQ-15 compliance review:** both still open on the release checklist.

## Follow-ups outside this feature (proposals only, not edited)
1. **Roadmap FEAT-025 row:** effort 2.0 pw → about 3.1 pw (tech) / 3.2 pw (these tasks); remove the stale "do not ship ads in the MVP", "ATT" and "MVP rises to 11.4 pw" text (superseded 2026-11-18); resolve "Should" vs "consent becomes Must if ads ship"; note that cutting FEAT-025 forces cutting or redefining FEAT-026. Phase B total changes accordingly.
2. **Roadmap FEAT-016 and FEAT-027 rows:** FEAT-016 still says the label can say "no data collected" with a no-ads MVP; FEAT-027 says "not in MVP: no consent state" while Phase B lists it (PRD section 11 (c), (d)).
3. **FEAT-026 PRD (at its `/draft-prd` or next change):** CR-5 (report `notAdFree` or `adFree` within [N] s of cold start; define the first start with no cache); implement and register `AdFreeEntitlement` in get_it; its purchase and restore screens join the T18 FR-15 test.
4. **FEAT-027 PRD:** may read `consentStateProvider` only (FR-36).
5. **FEAT-016 PRD:** OQ-2 and OQ-9 are still unticked although decided on 2026-11-26 (PRD section 11 (e)); can ride on the D1 bump if the Product Owner wants.

## Test record
_Filled in by T01, T03, T09, T13, T14, T20, T21, T23, T24, T25 and T26 (one row per check: date, device or CI run, result). Sample IDs and synthetic images only. No real ID, URL, account, file name, path or anything personal; use `[PLACEHOLDER]`._

| Date | Task | Check | Device / run | Result |
|---|---|---|---|---|
| 2026-12-05 | T01 | Device | Real phone (arm64, Android API 36, 4 GB RAM, Google Play services present), at the Product Owner's request instead of the emulator (2026-12-05) | No phone setting changed; proxy read `null` before and after; spike app uninstalled; branch and worktree deleted |
| 2026-12-05 | T01 | V1 versions | Local build, Flutter 3.50.1 | **Pass.** `google_mobile_ads` 9.2.0 (needs Flutter ≥ 3.38.1, Dart ≥ 3.10, plugin minSdk 24) pulls `play-services-ads` 25.5.0 and UMP `user-messaging-platform` 4.0.0; `url_launcher` 6.3.3. Proposed exact pins: those. UMP on the certified-CMP list: not checked offline [Hypothesis], checklist row. Build note: with these Kotlin plugins the build needs `kotlin.incremental=false` in `android/gradle.properties` (pub cache on C:, project on G: breaks Kotlin incremental caches) |
| 2026-12-05 | T01 | V2 merged release manifest | Local release build, gates read-only | **Fail as expected (gates name every item).** Permissions added: INTERNET (plugin), ACCESS_NETWORK_STATE, AD_ID, ACCESS_ADSERVICES_AD_ID, ACCESS_ADSERVICES_ATTRIBUTION, ACCESS_ADSERVICES_TOPICS (all `play-services-ads-api`), WAKE_LOCK (`play-services-measurement-sdk-api`), FOREGROUND_SERVICE (`work-runtime`). Activities: `AdActivity`, `OutOfContextTestingActivity`, `NotificationHandlerActivity`, `GoogleApiActivity`, `HsdpShimActivity`, url_launcher `WebViewActivity` (all not exported). Services: `AdService`, WorkManager `SystemAlarmService`, `SystemJobService` (exported, system-bound), `SystemForegroundService`, Room `MultiInstanceInvalidationService`. Receivers: 7 WorkManager receivers (`DiagnosticsReceiver` exported), `ProfileInstallReceiver` (exported). Providers: `MobileAdsInitProvider` (initOrder 100), androidx-startup `InitializationProvider` (WorkManager, lifecycle, profile installer). `uses-library` `android.ext.adservices`. `queries` added by the ads SDK: VIEW https browsable, CustomTabsService, calendar INSERT, VIEW sms, DIAL tel; package `com.android.vending` (`hsdp`). No new FileProvider; no `<property>`. 45 new Gradle modules, 14 new Dart packages (+ `flutter_web_plugins`) |
| 2026-12-05 | T01 | V3 start-up | Real phone, profile build of the real app with the plugin, Dart never calls the SDK | **Pass with CR-11.** App-UID traffic after 45 s on the pick screen: 0 bytes (per-UID counters). SDK sets `OPTIMIZE_INITIALIZATION` and `OPTIMIZE_AD_LOADING` to true itself. Still instantiated at process start without network: `MobileAdsInitProvider` and WorkManager (log "Initializing WorkManager with default configuration"). No override needed for "no traffic"; "no SDK start-up" in AC-5.1/NFR-12 holds only as "no initialise call and no traffic" (CR-11 triggered). Not recommended: removing `MobileAdsInitProvider` (risk of SDK breakage) |
| 2026-12-05 | T01 | V4 consent states and TCF | Real phone, debug spike, UMP debug geography EEA plus test device `[PLACEHOLDER]` | **Pass (fallback not needed); Risk 1 confirmed.** UMP statuses: `unknown`, `required`, `notRequired`, `obtained` only. After "Do not consent": status `obtained`, `canRequestAds` true, `IABTCF_PurposeConsents` `00000000000`, and a sample banner then **loaded and recorded an impression** (limited ads). After "Consent": `11111111111`. Keys live in the default shared-preferences file `<applicationId>_preferences.xml`: `IABTCF_gdprApplies` int, `IABTCF_PurposeConsents` string (purpose 1 = first character). Readable from Dart through `jni` (already a dependency) inside the ads folder; no Kotlin file needed. UMP also stores `IABTCF_UserConsentRecordId` (vendor consent record ID, on the phone) |
| 2026-12-05 | T01 | V5 non-personalised | Plugin source 9.2.0 | **CR-8 triggered.** `AdRequest(nonPersonalizedAds: true)` is sent by the plugin as an `AdMobAdapter` network-extras bundle `npa=1`; our Dart `extras` map stays empty. Interplay of `npa` with TCF and the console "non-personalised only" setting not verifiable offline [Hypothesis]: keep the console checklist row. Banner auto-refresh: console setting [Hypothesis], checklist row. `RequestConfiguration` supports a content-rating cap (OQ-6) |
| 2026-12-05 | T01 | V6 sample IDs | Plugin example 9.2.0 | **Pass.** Google's published sample app ID and adaptive-banner unit share the prefix `ca-app-pub-3940256099942544`; the build check can refuse that prefix in release and require it in debug. Flutter passes dart-defines to Gradle as the `dart-defines` project property (base64, comma-separated) |
| 2026-12-05 | T01 | V7 form behaviour | Real phone, debug spike | **Pass with new findings.** The consent form shows with the sample app ID (E1 not needed for debug forms). Real region of the phone: `notRequired`, no form. **Back does not close the form** (it stays until the user chooses); the app cannot close it (no close API). The privacy-options form opens on demand (`privacyOptions = required` after an answer). Each cold start reports `unknown` / `canRequestAds` false until the update returns (about 1.6–2.1 s online), even with a stored answer. Share-in over the form: no close API, so CR-7 stands; real-app check moves to T25 |
| 2026-12-05 | T01 | V8 capture method | Real phone | **Partial.** Per-UID byte counters (`dumpsys netstats detail`, `mAppUidStatsMap`) work: 0 bytes before any SDK call, about 749 KB received and 92 KB sent after initialise plus one banner. Hostname logging through a global proxy was **not** run: on a real phone it changes the phone's global proxy for all apps, which needs the Product Owner's OK. Play-services-process traffic (other UID) is not counted |
| 2026-12-05 | T01 | V9 no Play services | — | **Not run locally** (the phone has Play services). Moves to the first CI run P1 on the API 28 emulator |
| 2026-12-05 | T01 | V10 16 KB and size | Local release APKs | **Pass.** The SDK adds no native library; `zipalign -P 16` and every `LOAD` segment pass. Release APK (3 ABIs): 56,616,877 → 61,398,541 bytes (+4.78 MB) |
| 2026-12-05 | T01 | V11 platform view, size, teardown, TalkBack | Real phone, debug spike | **Partial.** The plugin uses hybrid composition (`initSurfaceAndroidView`). Anchored adaptive size is known before load and equals the loaded size (780x54 dp in landscape). Dispose then push: next route drew normally. Accessibility dump exposes only the "Test Ad" label of the banner. TalkBack itself was **not** turned on (setting change on the phone): moves to T25 with the Product Owner's OK |
| 2026-12-05 | T01 | V12 initialise cost | Real phone, profile spike | **Pass.** `MobileAds.initialize` after the first frame: 1.65–1.98 s, asynchronous; no skipped frames or Davey reports; banner loaded 2.8–2.9 s later. Real-app time-to-interactive comparison stays in T24 |
| 2026-12-05 | T01 | V13 closure and scan | Local `flutter test test/privacy/` | **Pass.** Whole-tree scan hits only the file importing the plugin; `GeneratedPluginRegistrant.java` gives no hit, so the exemption is the ads folder only. Dart closure adds `google_mobile_ads`, `webview_flutter` (+ android, platform_interface, wkwebview), `url_launcher` (+ 7 platform packages), `flutter_web_plugins`, `web` |
| 2026-12-05 | T01 | V14 url_launcher | Merged manifest | **Partial.** No own `queries` entry needed: the ads SDK already declares VIEW https; `url_launcher` adds a non-exported `WebViewActivity`. "No browser" result not tested on the phone (would need a setting change); covered by a fake in T19 [Hypothesis] |
| 2026-12-05 | T01 | G0 | Product Owner | **Accepted as proposed:** (1) V2 permission and component list accepted; Topics and Attribution permissions removed under F3, the rest kept; (2) V3: CR-11, not ADR-008 Option B; (3) new CR-12 (the consent form is answered, not dismissed: Back does not close it) and CR-13 (each cold start is `unknown` until the consent update returns, so an offline cold start shows no ad) join the D1 bundle with CR-8 and CR-11; (4) proxy hostname logging and TalkBack on the real phone are asked for again at T23 and T25 |
| 2026-12-05 | T03 | D1 | Product Owner | **Passed.** FEAT-025 PRD 1.1 and FEAT-016 PRD 2.0 re-approved (`/approve`); CR-2 = no limit, no stored count (no `PromptCounter`, -0.25 d); FEAT-016 major bump accepted, back to Approved; E1 not ready (no publisher account yet), OQ-T2 (b) asked again at T10 |
| 2026-12-05 | T07 | SDK in the build | Local release build; real phone (debug) | **Pass.** Both gates pass (17 manifest self-tests; 93 Gradle modules reviewed); `aapt2 dump permissions`: WRITE_EXTERNAL_STORAGE (max 28), INTERNET, ACCESS_NETWORK_STATE, AD_ID, ACCESS_ADSERVICES_AD_ID, WAKE_LOCK, FOREGROUND_SERVICE and the AndroidX receiver permission, equal to the D1 set; Topics and Attribution removed by name. No V3 start-up override needed (SDK sets its own optimise flags). Debug build on the phone opens the pick screen with no crash (SDK not initialised); uninstalled after. `flutter analyze` clean; `flutter test` 1078 passed. Release still falls back to the sample app ID until T10 (E1 open) |
| 2026-12-05 | T09 | Consent mapping on device | Real phone (instead of the emulator, PO 2026-12-05), debug, sample app ID, UMP EEA debug geography, test device `[PLACEHOLDER]` | **Pass.** Throwaway integration probe through `GmaAdsPlatform` and `AndroidTcfReader` (jni): "Do not consent" read `gdprApplies` 1 and purposes `00000000000`, mapped to `refused`; "Consent" read `11111111111`, mapped to `obtained`; privacy options required after either answer. Probe file deleted, app uninstalled, no phone setting changed. Host tests: all six mapping rows plus missing, empty and unreadable signals; throwing and hanging calls return the failure value (`guarded`) |
| 2026-12-05 | T10 | Ad IDs and request | Local builds | **Pass.** E1 ready: the Product Owner created the ad network app and a banner unit; real app ID in git-ignored `android/local.properties`, real banner ID in git-ignored `ads.env.json` (values `[PLACEHOLDER]` here). `checkAdIds` refuses a release with no banner define (PRD section 8 message), passes `flutter build apk --release --dart-define-from-file=ads.env.json` (merged manifest has no sample app ID), passes debug; its 4 self-test mutations (release with the sample app ID, with `[PLACEHOLDER]`, with an empty banner ID; debug with a non-sample app ID) are refused. Request test: only the non-personalised flag; keywords, content URL, neighbouring URLs, extras and mediation extras empty. Audience: rating cap G, age treatment unspecified. OQ-T2 (b) not needed. The CI release build needs the two repository variables before P1 (T13) |
| 2026-12-05 | T14 | G1 | Product Owner | **Accepted as written:** `design.md` 0.1 (lean pass, no comps): layout L-B (no CR-9), slot hairline plus gap with no visible caption, the section 4 English copy including "Google" and the advertising-ID sentence, the section 5 G2 screenshot list |
| 2026-12-05 | T13 | P1 CI | Run 47412200129 | **Failed (3 jobs), fixed, re-run pending.** (1) Build and tree-shaking jobs: `checkAdIdsRelease` refused the app ID: the CI step appended it to `android/local.properties`, which has no trailing newline on the runner [Hypothesis], so the line merged; now passed as the Gradle env property `ORG_GRADLE_PROJECT_exactsize.adsAppId` (proved locally) and trimmed; the tree-shaking script gains the banner define. Variables checked by pattern only (both well-formed). (2) API 28 job: `pick_share_test` driver used `<package>/.Activity`, wrong since the application ID changed (activities keep the `com.exactsize.exact_size` class package); drivers and `tool/export_reliability.dart` now use the full class name; `pick_share_test` passes on the real phone. CI time not compared yet (failed run 15 min) |
| 2026-12-05 | T17 | Layout L-B | Host tests; real phone | **Pass.** Rect test: title, keys, plaque and privacy entry at the same rect with a 0 and an 85 dp slot at 360x640 and 411x891, text 1x and 2x, scroll offset 0. Pick goldens regenerated for L-B (accepted at G1). `app_start_test` and `pick_share_test` pass on the real phone. `flutter test`: 1113 passed |
| 2026-12-05 | T18 | Placement | Host tests | **Pass.** `placement_test.dart`: `AdSlot(` only in `pick_screen.dart` as `AdPlacement.pick`; no file under crop, target, compression (result), preview, export, presets or privacy builds or imports the slot; a planted slot in the crop screen fails with both PRD messages. Scope note: FR-15 is proved structurally (one construction site plus the isolation test's importer list) and by `ad_slot_test.dart` (a pushed route releases the pick slot), not by rendering each photo screen with a synthetic photo |
| 2026-12-05 | T13 | P1 CI, retries | Runs 47416516969, 47430581402, 47436906262 | **Failed, each cause fixed.** (1) `UnmountedRefException` in `app_start`: `AdsController` used its ref after disposal; mounted checks after every platform await, with a test. (2) AGP lint crashed on `webview_flutter_android` under JDK 17 (`List.removeLast`); CI now uses JDK 21 like the dev machines. (3) Maven Central 429 in tree shaking (transient). (4) `target_flow` "temp file and capture gone": the banner's WebView and the ads module write their own caches; the scan skips `cache/WebView`, `cache/Crash Reports`, `cache/oat` and `cache/org.chromium.android_webview` and names leftovers on failure. One run lost its emulator job to an SDK download error (infrastructure) |
| 2026-12-05 | T13 | P1 CI | Run 47440230981 | **Pass.** All three jobs green: FEAT-016 gate markers, release build with the ID check fed by CI variables, 16 KB alignment, tree shaking, API 28 emulator (default image, no Play services: V9, no crash) with the ads build. Time 18 min 03 s against 14 min 09 s for the last green run before ads (47372491286): +3 min 54 s |
| 2026-12-05 | T20 | G2 screenshots | Real phone (instead of the emulator, PO 2026-12-05), profile builds, sample IDs; EEA debug geography with test device `[PLACEHOLDER]`; debug entitlement override | **Accepted by the Product Owner.** Shots 1 to 5 of design.md section 5 (slot collapsed, sample banner, consent form, Ads section with Ad choices, Ads section ad-free); shot 6 skipped by PO decision (covered by `ads_section_test.dart`). The pass found and fixed two bugs: the banner never loaded when the SDK became ready on an idle screen (AdSlot now requests a frame), and the consent form never opened on a cold start (the check re-runs when the first status arrives). "Do not consent" chosen in the form; font scale untouched (0.85); every test build uninstalled |
| 2026-12-05 | T21 | Translations | Host tests; `/l10n-translate` es, pt, hi, id, ar | **Pass, AI-reviewed only.** 8 ads keys in all five ARBs (pt-BR in `app_pt.arb`, `pt_BR` falls back); `untranslated_messages.json` empty; blind back-translation review by Claude Sonnet and a second review of the 4 high-risk keys by Claude Haiku per language, logged in `docs/l10n/ai-review-log.md`; no banned claim; copy test now requires every ads key translated in every locale; 200% at 360x640 passes in all five locales and RTL in ar. Open list (English wording, 4 items) waits for the Product Owner |
| 2026-12-05 | T22 | Claims, Data safety draft, checklist | `claims.md` 0.5; local release APK (arm64) | **Pass.** C12–C16 added with check types (C12 and C16 device evidence = release-checklist capture, pending, T23 cut); C1, C5, C6, C7 ads columns confirmed; inventory ads column drafted from the vendor disclosure as [Hypothesis] rows, page [PLACEHOLDER]; permission table equals `aapt2 dump permissions` on the release APK (T07 set, receiver permission renamed to `com.trinomiallabs.exactsize`); offline rows F11 added (pending, release candidate); release checklist rows for FR-13, FR-34, vendor console, ad IDs and Android vitals. New test: every claim ID cited in `app_en.arb` has a register row. Policy URL set in the app to the Product Owner's `https://www.trinomiallabs.com/exact-size-privacy-policy` (not live yet; the checklist blocks release until it serves the policy) |
| 2026-12-05 | T25 | Core-flow regression, share-in, TalkBack, form languages | Product Owner decision | **Marked done by the Product Owner without the device runs.** Not run on a device: airplane-mode cold start through Save and Share with the ads build, vendor-unreachable row, `pick_share_test` with EEA debug geography, TalkBack on the slot and form, consent-form language per locale (OQ-11). Covered elsewhere: `offline_test.dart` and `pick_share_test` with the ads build passed in the API 28 CI run (P1, 47440230981); share-in on the real phone (T13 fix); slot and section semantics in widget tests (T16, T19); the release-checklist offline rows and form-language row remain. [Hypothesis] the untested rows hold |
| 2026-12-05 | T26 | P2 CI | Run 47502977838 (commit e4ab8f4) | **Pass.** All three jobs green: analyze, 1132 host tests, release APK with the ID check fed by CI variables, FEAT-016 gate markers, 16 KB alignment; native tree shaking; API 28 emulator (default image without Play services) with the bundle, memory profile, offline step, share-in, target flow, export and reliability runs, all with the ads build. Time 11 min 54 s, against 18 min 03 s for P1 (47440230981) and 14 min 09 s for the last green run before ads (47372491286). Local `flutter analyze` clean and `flutter test` 1132 passed before the push. Open items updated for G-final |
| 2026-12-05 | T26 | G-final | Product Owner | **Accepted.** The Product Owner accepted the 12 open items as listed (release-checklist rows still to do before store submission: live policy page, Data safety and console settings, release-build capture, signing key, OQ-15 review). Cut tasks T23 and T24 stay cut |

## Instructions for Claude Code
- Read `prd.md`, `tech.md`, ADR-008, ADR-001, ADR-006 and ADR-007 before starting a task.
- Implement only the current task, in order; tick its checkbox, commit, and add a line to `docs/CHANGELOG.md` when done. Push only at P1 (T13) and P2 (T26); run `flutter analyze` and `flutter test` locally first.
- Gates: only T02 may run before G0; nothing after T03 before D1 (both PRDs re-approved); no visible UI work (T15–T20) before G1; T21 only after G2; stop at every failing gate and report to the Product Owner.
- UI rule: before designing or building any real UI screen, stop and tell the Product Owner (impeccable, decision 2026-11-20). T14 is that stop. impeccable runs lean: no image comps, no reviewer subagents, one round, one emulator screenshot per key state.
- Never loosen a FEAT-016 gate (allow-lists, exempt map, reviewed lists, banned phrases, floors) or use `tools:node="remove"` beyond what D1 approved.
- Never set a PRD, tech or tasks status to Approved, Rejected or Implemented; T03 (and a CR-9 change at G1) set `Under Discussion` only.
- Translations only through `/l10n-translate <lang>` typed by the Product Owner, status `AI-reviewed only`.
- Emulator: check `adb devices` first; keep Medium_Phone_API_36.1 running; API 28 only in CI; restore every changed setting, the global proxy above all.
- Privacy: sample ad IDs outside release, synthetic images only, `[PLACEHOLDER]` for every ID, URL or credential; nobody taps a live ad.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-04 | First draft |
| 1.0 | 2026-12-04 | Approved by the Product Owner |
| 1.1 | 2026-12-05 | T23 (network capture) cut by the Product Owner; T25 no longer depends on it and its vendor-unreachable row becomes a known limit; T22's real-phone capture is the only device evidence for S1, S2 and S5. T24 (memory, start-up, size) also cut: NFR-1 and NFR-2 unmeasured; T26 no longer depends on it; effort 16.0 → 14.25 d. Approved by the Product Owner the same day |
