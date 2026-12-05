---
id: FEAT-026-TASKS
title: Paid ad-free upgrade (one-time purchase) — Implementation Tasks
status: Approved
version: 1.1
updated: 2026-12-05
links: [FEAT-026, FEAT-026-TECH, ADR-009, ADR-001, ADR-008, FEAT-025, FEAT-025-TASKS, FEAT-016, FEAT-016-CLAIMS, FEAT-019, PRIVACY-POLICY]
---

# FEAT-026 — Implementation Tasks

Milestone: R1 Phase B (MVP, Should). Work top to bottom, one task at a time. Sizes are person-days; each task is one PR. Total about 9.75 d, as in tech section 12.3 (see Effort reconciliation).

Module paths follow tech section 2.1: new `lib/features/ad_free/{domain,data,presentation}` and `test/ad_free/`; changed `lib/features/ads/data/ads_module.dart`, `lib/features/ads/presentation/ads_section.dart`, `lib/features/privacy/presentation/privacy_screen.dart`, `lib/main.dart`, `pubspec.yaml`, `lib/l10n/app_*.arb`, `android/app/build.gradle.kts`, `android/app/reviewed_dependencies.txt`, `tool/privacy/reviewed_packages.txt`, `test/ads/{ads_isolation_test,placement_test}.dart`, `test/privacy/{privacy_copy_test,whole_tree_scan_test}.dart`, `docs/features/FEAT-016-on-device-privacy/claims.md`, `docs/legal/privacy-policy.md`.

**Already built, reused, not planned again:** `AdFreeState`, `AdFreeEntitlement`, `AlwaysNotAdFree` and the debug override (FEAT-025 T02, T08); `AdsController`'s fail-closed handling of `unknown` (FEAT-025 T11, unchanged); `CheckMergedManifest` with its permission, component and `queries` allow-lists and self-test mutations (FEAT-016, FEAT-025 T04, T05); `checkReviewedDependencies` and `reviewed_packages_test.dart`; the whole-tree scan and its `exempt` map; `privacy_copy_test.dart` with the register-ID check (FEAT-025 T22); backup exclusion rules (FEAT-016 T03); the `AdsOutcomeLog` enum-log pattern; the bidi-isolate pattern in `outcome_messages.dart`; the `AppLifecycleListener` pattern in `pick_controller.dart`; the CI build and API 28 emulator jobs (JDK 21, 16 KB alignment step); gen-l10n with six languages; the synthetic fixture generator.

**Decisions used:** PRD 1.0 (OQ-1 decided: ad removal only; OQ-2 to OQ-11 at their recommended defaults: one row in the Ads section, `notAdFree` at N = 10 s unverified, `adsRemoved` unchanged, C16 reworded, tamper accepted, revoke on the first OK-absent answer, 24 h cadence). Tech 1.0 (OQ-T1 to OQ-T8 at defaults). ADR-009 option B, with option C as the fallback chosen only at G0. The FEAT-016 change requests B1 to B7 (tech section 7.3) are **not** decided: they are gate D1.

**Reading of FR-24 "in the same change that adds billing" [Assumption]:** the pin, manifest entries, reviewed lists and any scan exemption land in one PR (T06); claims, inventory, explainer row and translations land before G-final (T11, T14, T16, T18), as FEAT-025 did. The Product Owner confirms this reading at D1.

## Test devices and run rules
- **Device checks use the real phone** (Realme 2 Pro, the reference phone; its serial is kept in local notes only, never in docs, commits or the Test record). Check `adb devices` first. **Uninstall every test build after each run.**
- The local emulator (Medium_Phone_API_36.1, `-memory 2048`) is used only if the Product Owner asks; start it only if `adb devices` lists none, never kill it.
- **API 28 without Play services runs only in CI.** CI must stay green with **JDK 21**. Push only at **P1** (end of T08) and **P2** (T21); run `flutter analyze` and `flutter test` locally before each push. A throwaway CI run (spike) is slim, has `timeout-minutes` and bounded waits.
- Note every phone setting before changing it (airplane mode, Wi-Fi, Play Store enabled, Play account, locale, font scale, TalkBack, global proxy) and restore it after. **Signing out of Play, switching accounts, clearing Play Store data, disabling the Play Store, TalkBack and any global proxy need the Product Owner's OK first** (it is the Product Owner's phone). `adb shell settings get global http_proxy` must read `:0` or `null` at the end of any run that touched it.
- Before every screenshot check the foreground app (`adb shell dumpsys window | grep mCurrentFocus`); capture only ExactSize screens and Google Play's purchase sheet over them.
- Synthetic images only. Test purchases only by licence-tester accounts with Play's test instruments [Hypothesis: no real charge]; never a real card. No real product ID, price, order ID, purchase token, account or email in docs, logs, commits or the Test record: `[PLACEHOLDER]`. The product ID lives only in code (OQ-T2), set when E3 exists.

## External input (Product Owner actions, outside the repo)
| ID | Product Owner action | Needed by | Meanwhile |
|---|---|---|---|
| E1 | Release signing: create the upload key, keep it outside the repo, enrol in Play App Signing (FEAT-025 Open item 12). The Gradle release signing block (reading a git-ignored properties file, values `[PLACEHOLDER]`) is **not** in tech section 2.1: the Product Owner wires it, or asks for it as a small tech.md change | T09, T17 | T02–T08, T10–T16 proceed with the fake gateway |
| E2 | Play Console: app entry, internal test track, upload of a signed build, tester opt-in | T09, T17 | as E1 |
| E3 | In-app product: one-time, managed, non-consumable `[PLACEHOLDER: product ID]`; title and description promise ad removal only (FR-30); active, with a price (a provisional price is enough for testing) | T09, T17; product ID const set in code then | Gateway uses `[PLACEHOLDER]`; queries answer "none" |
| E4 | Licence testers `[PLACEHOLDER]` in Play Console licence testing and on the test track; check that a slow (pending) test instrument is offered [Hypothesis] | T09, T17 | as E1 |
| E5 | OQ-2: base price and regional price points | Release (T20 checklist row) | Not blocking any task |
| E6 | Optional: one real purchase on a Bangladeshi Play account (tech 7.1, PRD section 10 flag 1) | T17 (optional row) | Recorded as "not run" if absent |
| E7 | Refund or revoke of test orders in Play Console order management | T09 (V6), T17 (refund row) | — |

## Decision gates
| Gate | Task | Needs from the Product Owner | Passes when | If it fails |
|---|---|---|---|---|
| G0 Spike review | T01 | Read the build-side record (V1, V2, V3, V7, V11, V12, V14). Choose: keep option B with the proposed exact pin, or switch to ADR-009 option C (V1 Billing Library below Play's minimum, or V7 reconnect loop or hang the gateway cannot bound). Accept the V2 entries to go into D1 | Every build-side row recorded with a result; pin or option C chosen; any tech.md change proposed | Stop. Only T02–T04 (fake gateway) may run. Option C: propose the tech.md change, the swap of T06 and T07 to a Kotlin bridge and the effort change before any further task |
| D1 Change requests | T05 | `/approve FEAT-016` on its version bump carrying B1 to B7; acknowledgement of the FEAT-025 change-log line (Ads-section row, `AdsModule`); confirm the FR-24 reading above | FEAT-016 PRD Approved again; B-items with a named consequence if rejected | No task that adds the plugin, a gate entry or a claim (T06 onward) starts |
| G0b Play behaviour review | T09 | E1–E4 done. Read V4, V5, V6, V8, V9, V10, V13. Decide OQ-9 if V4 shows OK-empty answers while signed out or after an account switch (R2) | Every row recorded; purchase test procedure written; OQ-9 kept at default, or a PRD change proposed | A PRD change (OQ-9 two-answer revoke) stops T17 and G-final until `/approve FEAT-026` on it; T10–T16 may continue |
| G1 Design | T10 | Told before any visual work. One lean impeccable pass on Material 3: Remove-ads screen layout and states, the "Remove ads" row, final English copy, the G2 screenshot list | Design reference and acceptance (or named fixes) recorded | No visible UI work (T11–T15) |
| G2 Screenshots | T15 | Look once at one screenshot per key state from G1 | Accepted, or fixes named and done in T15 | Fixes before T16; a scope change is a PRD change |
| G-final Evidence and CI | T21 | Accept the Test record, the Purchase test record, P2 CI and the Open items | P2 green; every Purchase test record row Pass or an accepted known limit; no ad-host traffic when `adFree` (S5); no token or personal data in logs; no false claim; Open items accepted | Stop and report. Otherwise the Product Owner may type `/approve FEAT-026 implemented` |

### Change-request schedule
| Item | Gate | Doc changed (version bump, Change log line) | Triggered | Needed before |
|---|---|---|---|---|
| B1 BILLING permission in the allow-list | D1 | FEAT-016 PRD | Always (entry name from V2) | T06 |
| B2 billing `queries` entries | D1 | FEAT-016 PRD | Always (entries from V2) | T06 |
| B3 billing components | D1 | FEAT-016 PRD | Only if V2 finds a provider, service or receiver; else a "no change" line | T06 |
| B4 reviewed Dart and Gradle lists | D1 | FEAT-016 PRD | Always (closure from V3) | T06 |
| B5 source-scan exemption for `lib/features/ad_free/` | D1 | FEAT-016 PRD | Only if V3 shows a scan hit | T06 |
| B6 `claims.md`: C16 reworded, C17, inventory row, permission table, S5, S6, purchase test record | D1 | FEAT-016 PRD; `claims.md` edited in T18 and T20 | Always | T11 (copy-test keys), T18, T20 |
| B7 offline matrix rows | D1 | FEAT-016 PRD; `claims.md` in T18 | Always | T18 |
| FEAT-025 note | D1 | FEAT-025 Change log line (Ads-section row, `AdsModule` registration; PRD section 11). Whether this needs a FEAT-025 version bump is the Product Owner's call | Always | T08, T14 |
| OQ-9 two-answer revoke | G0b | FEAT-026 PRD (minor or major as the Product Owner decides), tech.md, T04 | Only if V4 shows R2 | T17 |
| ADR-009 option C | G0 | tech.md (sections 2.1, 7.3, 12.3), this file | Only if V1 or V7 fails | T06 |

## Tasks

### - [x] FEAT-026-T01 — Stage 7 spike, build side (V1, V2, V3, V7, V11, V12, V14) — gate G0
- **Goal:** confirm the plugin pin or trigger option C before any billing code enters the build.
- **Implements:** verification for FR-1, FR-5, FR-16, FR-21, FR-24, NFR-1, NFR-5, NFR-10, NFR-11 · **ADRs:** ADR-009, ADR-001
- **Depends on:** — (no Product Owner set-up needed)
- **Size:** 1.0 d (spike line, with T09). Merges no code.
- **Files:** a local throwaway branch with `in_app_purchase_android` added; nothing merged.
- **Scope:** per tech section 13. V1: newest version compatible with Flutter 3.50.1, Dart 3.14, current AGP, minSdk 28; the Billing Library version it pulls; Google Play's current minimum Billing Library version (vendor docs, generic queries only); the section 4 wrappers still exist. V2: merged release manifest diff and `aapt2 dump permissions` (expect BILLING only, no INTERNET from billing); 16 KB alignment and APK size delta. V3: Dart and Gradle closure; whole-tree scan hits including `GeneratedPluginRegistrant.java`. V7: no Play: a slim throwaway CI run on the API 28 image, or the phone with the Play Store disabled (Product Owner's OK, re-enabled after); time to answer, reconnect attempts in 60 s, no crash, `unavailable` within 10 s. V11: time to first frame before and after the plugin on the real phone, no billing connection before the first frame, gap between process start and `start()` (OQ-T6). V12: the `getApplicationSupportDirectory()` path lies in a domain excluded by `data_extraction_rules.xml`. V14: injectable generates a module method with a `@Named` parameter.
- **Done when:** one Test record row per V1, V2, V3, V7, V11, V12, V14 (result; Pass, Fail or fallback); proposed exact pin; the B1–B5 entries listed for D1; G0 recorded with the Product Owner's choice; the spike branch deleted; spike app uninstalled; phone settings restored.

### - [x] FEAT-026-T02 — Domain: `BillingGateway`, `AdFreeRecord`, fake gateway (may run before G0)
- **Goal:** the store-neutral seam and the cache record, pure Dart, testable without Play.
- **Implements:** FR-3 (no-cache definitions), FR-5, FR-27, NFR-4 · **ADRs:** ADR-009, ADR-001
- **Depends on:** —
- **Size:** 0.5 d
- **Files:** `lib/features/ad_free/domain/billing_gateway.dart` (section 4 enums, sealed results, interface), `lib/features/ad_free/domain/ad_free_record.dart` (parse, encode, validity, 24 h staleness, future time), `test/ad_free/fake_billing_gateway.dart` (scriptable answers, hang, throw, update stream, call counter), `test/ad_free/ad_free_record_test.dart`. No plugin, no DI, no `pubspec.yaml` change.
- **Done when:** `ad_free_record_test.dart` passes: valid `v: 1` records; missing, bad JSON, unknown version, unknown state → no cache; extra fields ignored; encode writes exactly the keys `v`, `state`, `verifiedAt`; future `verifiedAt` valid but stale; 23 h fresh, 25 h stale; `flutter analyze` clean; the whole-tree scan passes unchanged.

### - [x] FEAT-026-T03 — `AdFreeCache` and `AdFreeLog` (may run before G0)
- **Goal:** atomic, app-private cache file and an enum-only log.
- **Implements:** FR-5, FR-6 (write API only), FR-23, NFR-3 · **ADRs:** ADR-001
- **Depends on:** T02
- **Size:** 0.25 d
- **Files:** `lib/features/ad_free/data/ad_free_cache.dart` (`dart:io` + `path_provider`, temp file then `rename`, 1 s read cap, every I/O error → no cache), `lib/features/ad_free/data/ad_free_log.dart` (enum names only, `AdsOutcomeLog` pattern), `test/ad_free/ad_free_cache_test.dart`.
- **Done when:** cache tests pass with a temp dir: round trip; corrupt and truncated file → no cache, no throw; a write interrupted before `rename` leaves the old record; a slow read past 1 s → no cache; log output for each enum is the enum name and nothing else.

### - [x] FEAT-026-T04 — `AdFreeService` state machine (may run before G0)
- **Goal:** `AdFreeEntitlement` implementation with the N-s bound, triggers, single flight, refund and pending rules, all against the fake.
- **Implements:** FR-2, FR-3, FR-4, FR-6, FR-8 (grant and retry rule), FR-9, FR-10 (service side), FR-12, FR-13, FR-15 (restore path), FR-21 (errors caught), FR-22, FR-27, NFR-2, NFR-3, NFR-9 · **ADRs:** ADR-009, ADR-001
- **Depends on:** T02, T03
- **Size:** 1.0 d
- **Files:** `lib/features/ad_free/data/ad_free_service.dart` (events E1–E14 of tech section 2.3; `_set` guard; broadcast `changes`; serialised writes; lazy gateway with dispose after `unavailable`; E12 back-off 60/120/240 s, max 3; resume trigger via `AppLifecycleListener`; first-frame wait behind an injectable hook so tests control it), `test/ad_free/ad_free_service_test.dart` with `fake_async`.
- **Done when:** `ad_free_service_test.dart` passes with one test per E1–E14 row, including: cache → definitive ≤ 1 s; no cache + OK owned / OK none / error / silence → `notAdFree` at 10 s, file not written; after a definitive state every failure kind never yields `unknown`; cached `adFree` + OK none → `notAdFree` emitted, file updated, no UI call; error never revokes; OK pending only → `notAdFree` unverified, no write; purchase update PURCHASED emits before the write in the same turn; concurrent triggers → one query; resume at 23 h no query, 25 h and future one query; retry cap 3; no `Timer.periodic`; `changes` never errors and never repeats a value.

### - [x] FEAT-026-T05 — FEAT-016 change requests B1–B7 and the FEAT-025 note — gate D1
- **Goal:** get the gate and register changes approved before the plugin enters the build.
- **Implements:** document prerequisites for FR-24, FR-26, FR-28 · **ADRs:** ADR-009, ADR-008
- **Depends on:** T01 (G0)
- **Size:** 0.25 d (from the CI buffer line)
- **Files:** `docs/features/FEAT-016-on-device-privacy/prd.md`: version bump (the Product Owner decides minor or major; B1 and B2 widen what FEAT-016 allows), status `Under Discussion`, one Change log line per B1 to B7 with the exact V2 and V3 entries (B3 and B5 as "not needed" lines if V2 and V3 say so). `docs/features/FEAT-025-ads-consent/prd.md` Change log: one line for the Ads-section row and the `AdsModule` registration (version handling per the Product Owner). `claims.md` is not edited here (T18, T20). tech.md only if G0 asked for a change. Tell the Product Owner; only `/approve` sets Approved.
- **Done when:** the diffs touch only version, status and Change log (plus the G0 tech.md change if any); `/approve FEAT-016` (or a rejection with a named consequence and a proposed tasks.md change) and the FR-24 reading are recorded in the Test record; D1 recorded.

### - [x] FEAT-026-T06 — Plugin pin and FEAT-016 gates (B1–B5)
- **Goal:** add the billing dependency and every gate entry in one PR so the build stays green.
- **Implements:** FR-24, NFR-5, NFR-11 · **ADRs:** ADR-009
- **Depends on:** T05 (D1)
- **Size:** 0.5 d
- **Files:** `pubspec.yaml` (`in_app_purchase_android: <exact pin from G0>`, no caret); `android/app/build.gradle.kts` (`CheckMergedManifest` reviewed permission map: BILLING with its note; `reviewedQueries` entries; B3 entries only if approved); `android/app/reviewed_dependencies.txt` and `tool/privacy/reviewed_packages.txt` (closure from V3, network and data notes); `test/privacy/whole_tree_scan_test.dart` `exempt` map only if B5 was approved. Self-test mutations for the new entries: an unknown billing-like permission and an unknown `queries` intent still fail.
- **Done when:** a local release build passes both gates and writes their markers; `aapt2 dump permissions` equals the D1 set; the new mutations fail naming the entry and pass once removed; 16 KB alignment passes; `flutter test test/privacy/` passes; `flutter test` passes.

### - [x] FEAT-026-T07 — `PlayBillingGateway`, mapping tests, isolation test
- **Goal:** the only file that touches the plugin, with Play results mapped to the section 4 enums and tokens kept in memory.
- **Implements:** FR-1, FR-7 (offer), FR-8 (acknowledge), FR-9 (lazy, dispose), FR-11, FR-16 (gateway side), FR-20 (folder bans), FR-21, FR-23, NFR-4, NFR-5, NFR-10 · **ADRs:** ADR-009
- **Depends on:** T02, T06
- **Size:** 1.0 d (0.75 gateway, 0.25 isolation tests)
- **Files:** `lib/features/ad_free/data/play_billing_gateway.dart` (product ID `const` = `[PLACEHOLDER]` until E3; 10 s `timeout` and `try/catch` on every call; acknowledge PURCHASED + unacknowledged, errors ignored; never consume; no obfuscated IDs; product-filtered update stream); `test/ad_free/play_billing_gateway_test.dart` (plugin `billingClientFactory` fake); `test/ad_free/ad_free_isolation_test.dart` (plugin import and `purchaseToken`, `orderId`, `originalJson`, `signature` only in the gateway file; no `consume`, `obfuscated`, `Timer.periodic`, `google_mobile_ads`, `url_launcher`, `webview`, `TextField`, `print`, `BEGIN PUBLIC KEY` in the folder; only `ads/domain/ad_free.dart` imported from `ads`; no core feature imports `ad_free`; self-tests plant each violation); `test/ads/ads_isolation_test.dart` (rule: `ads` imports nothing from `ad_free`); `integration_test/billing_no_play_test.dart` and one line in the API 28 emulator job of `.github/workflows/ci.yml` (tech 1.1 section 4, V7).
- **Done when:** every row of the tech section 4 mapping table has a passing test, including a client that is not ready answering `ok` (must be `OwnedNoAnswer(unavailable)`) and `serviceDisconnected` (no retry); a hanging and a throwing call return `OwnedNoAnswer` within 10 s; ack failure leaves `OwnedOk(purchased)`; dispose after `unavailable` stops reconnects (fake counts 0 after dispose); both isolation tests pass and each planted violation fails with its message; the no-Play integration test passes locally against the fake and runs in CI at P1 (no `OwnedOk`, an answer within 10 s, fewer than 5 connection attempts in 60 s).

### - [x] FEAT-026-T08 — DI, `AdsModule` registration, `main.dart` start, CI push P1
- **Goal:** release builds use the store entitlement; debug keeps the override.
- **Implements:** FR-2, FR-21 (start after first frame), FR-27, NFR-1 · **ADRs:** ADR-001, ADR-009, ADR-008
- **Depends on:** T04, T07
- **Size:** 0.25 d (P1 inside)
- **Files:** `lib/features/ad_free/data/ad_free_module.dart` (`@lazySingleton AdFreeService`, `@Named('store') AdFreeEntitlement`); `lib/features/ads/data/ads_module.dart` (`entitlementFor`: release → store; debug → `FixedAdFree` if `EXACTSIZE_ADS_ENTITLEMENT` is set, else store; OQ-T3); `lib/main.dart` (one line after `configureDependencies()`: `unawaited(getIt<AdFreeService>().start())`); generated DI; the existing `entitlementFor` test. V14's fallback (plain get_it registration) if G0 recorded it.
- **Done when:** the `entitlementFor` test covers release, debug with and without the override; `app_start_test` passes on the real phone (no crash, pick screen, no billing connection before the first frame per logcat status codes); build uninstalled; local `flutter analyze` and `flutter test` pass; P1 pushed and all CI jobs green with JDK 21, including the API 28 image without Play (app runs, `notAdFree`, no crash); P1 recorded.

### - [ ] FEAT-026-T09 — Stage 7 spike, Play side (V4, V5, V6, V8, V9, V10, V13) — gate G0b — needs E1–E4, E7
- **Goal:** learn what Google Play really answers before the purchase test record, and settle OQ-9.
- **Implements:** verification for FR-3, FR-8, FR-11, FR-12, FR-13, FR-14, FR-15, NFR-3, NFR-6, NFR-7 · **ADRs:** ADR-009
- **Depends on:** T01, T08; **Product Owner: E1, E2, E3, E4, E7.** If they are not ready when T08 is done, continue with T10–T16 and return here (the one allowed skip, see Instructions).
- **Size:** 0.5 d (spike line, with T01)
- **Files:** a throwaway probe build from the current branch (debug screen-less probe calling `AdFreeService` and the gateway; product ID const set locally); signed with the upload key and installed from the internal test track as V8 requires; nothing merged except the product ID const if E3 exists.
- **Scope:** per tech section 13: V4 query owned online, airplane mode, Play signed out, account switched, Play Store data cleared (Product Owner's OK for each setting); V5 pending with the slow test instrument, update while open, pickup after close, decline or expiry; V6 refund and revoke via E7, lag with and without opening the Play Store; V8 test set-up procedure (does a local debug build with the same application ID buy?); V9 sheet shown, cancel, Back, already owned, and the sheet is Play's own UI (C17); V10 acknowledge offline then later, process killed mid-purchase; V13 `formattedPrice` in `ar` and `hi` inside an isolate, TalkBack reading (Product Owner's OK).
- **Done when:** one Test record row per V4, V5, V6, V8, V9, V10, V13; the purchase test procedure written under the Purchase test record; mapping corrections (if any) fixed in the gateway with a test; G0b recorded with the OQ-9 outcome; settings restored; probe uninstalled; no real ID, order or account in the record.

### - [x] FEAT-026-T10 — Design pass: Remove-ads screen and "Remove ads" row (lean impeccable) — gate G1
- **Goal:** stop before any visual work and get one design approved.
- **Implements:** FR-17, FR-18, FR-19, FR-20, FR-30, NFR-6, NFR-7 · **ADRs:** —
- **Depends on:** T04 (states known); may run before T09
- **Size:** 0.25 d
- **Files:** `docs/features/FEAT-026-ad-free-purchase/design.md` (new, Proposed).
- **Scope:** tell the Product Owner first (CLAUDE.md UI rule). impeccable, lean (Product Owner 2026-11-21): one short pass on Material 3, **no image comps, no reviewer subagents, one round**. Content fixed by FR-20 (title, benefit, price and Buy, Restore, payment sentence, account sentence, status area); the states of tech section 2.5; the row directly below Ad choices; final English copy from PRD section 8 (sentences ≤ 20 words, no scarcity or guilt wording, ad removal only); RTL and 200% layout notes; the G2 list of one screenshot per key state (checking, offer, pending, done, unavailable, restore-none, Ads section row, Ads section ad-free, ar at 200% 360x640).
- **Done when:** `design.md` exists with layout, copy and the G2 list; the Product Owner accepted it or named fixes; G1 recorded.

### - [x] FEAT-026-T11 — English strings and copy-test keys
- **Goal:** all screen strings in `app_en.arb` with claim IDs.
- **Implements:** FR-11 (account note), FR-25, FR-30, NFR-12 · **ADRs:** —
- **Depends on:** T10 (G1; copy final)
- **Size:** 0.25 d
- **Files:** `lib/l10n/app_en.arb` (the `adFree*` keys of PRD section 8 as accepted at G1; `adFreeBuy` with an ICU `{price}` placeholder of type String; `@description` naming C16 or C17 where the PRD does; `adsRemoved` unchanged); `test/privacy/privacy_copy_test.dart` (claim-bearing keys `adFreeBenefit`, `adFreePayNote`, `adFreeDone` join the key list; banned list applies).
- **Done when:** gen-l10n runs; the copy test and register-ID check pass (C17's register row may be pending until T18: the test is updated in T18 if it requires the row, recorded); every new sentence ≤ 20 words (copy test); no key promises anything besides ad removal.

### - [x] FEAT-026-T12 — `RemoveAdsController`
- **Goal:** screen state, buy and restore, mapped from the service and gateway.
- **Implements:** FR-7, FR-10, FR-13, FR-14, FR-15, FR-16, NFR-2 · **ADRs:** ADR-001
- **Depends on:** T04, T07
- **Size:** 0.5 d
- **Files:** `lib/features/ad_free/presentation/remove_ads_controller.dart` (Riverpod `Notifier`; states of tech section 2.5; screen open triggers E14 and `loadOffer`; subscribes to `changes`), `test/ad_free/remove_ads_controller_test.dart`.
- **Done when:** controller tests pass: offer with the price verbatim; empty price → `unavailable`; hanging fake → `unavailable` at 10 s, Restore enabled; pending → Buy hidden; cancel → prior state, no message; already owned → restore path → `done`; Restore found / none / no answer → `done` / `adFreeRestoreNone` / `adFreeUnavailable`; purchase error → `adFreeError`; a purchase finished elsewhere → `done`.

### - [x] FEAT-026-T13 — `RemoveAdsScreen`, widget tests, placement
- **Goal:** build the screen as designed at G1, with no ad and full accessibility.
- **Implements:** FR-7, FR-16, FR-19, FR-20, FR-22 (UI side), NFR-2, NFR-6, NFR-7 · **ADRs:** —
- **Depends on:** T10 (G1), T11, T12
- **Size:** 0.75 d
- **Files:** `lib/features/ad_free/presentation/remove_ads_screen.dart` (`RemoveAdsScreen.open(context)` via `MaterialPageRoute`; price in a bidi isolate; status area `Semantics(liveRegion: true)`; targets ≥ 48 dp); `test/ad_free/remove_ads_screen_test.dart`; `test/ads/placement_test.dart` (`lib/features/ad_free/` joins `photoScreenDirs`).
- **Done when:** widget tests pass for every state; with a synthetic photo loaded in the app no `AdSlot` or ad widget appears in any state; Back returns with no message; each state change is announced once; price read with its currency; no colour-only state; ar at 200% on 360x640 is RTL with the price unclipped and in order; `placement_test.dart` passes and a planted slot in the folder fails.

### - [x] FEAT-026-T14 — "Remove ads" row, single entry point, entry-point test
- **Goal:** the only way to the screen, and it disappears when ad-free.
- **Implements:** FR-17, FR-18 · **ADRs:** ADR-008
- **Depends on:** T13
- **Size:** 0.25 d
- **Files:** `lib/features/ads/presentation/ads_section.dart` (optional `onRemoveAds`; row directly below Ad choices while not `adFree`; no import from `ad_free`); `lib/features/privacy/presentation/privacy_screen.dart` (`onRemoveAds: () => RemoveAdsScreen.open(context)`); the `AdsSection` widget test; `test/ad_free/entry_point_test.dart`.
- **Done when:** `AdsSection` test: row shown for `notAdFree` and `unknown`, hidden (static `adsRemoved` text) for `adFree`, callback called once on tap; `entry_point_test.dart`: exactly one `RemoveAdsScreen.open(` outside the folder, in `privacy_screen.dart`, and `adFree*` keys only in `ad_free/` and `ads_section.dart`, with a planted second call failing; `ads_isolation_test.dart` still passes; pick → privacy → row is at most 3 taps (widget test).

### - [x] FEAT-026-T15 — Screenshots — gate G2
- **Goal:** one look by the Product Owner at the built screen.
- **Implements:** NFR-6, NFR-7, FR-17, FR-20 · **ADRs:** —
- **Depends on:** T14
- **Size:** 0.25 d
- **Files:** none in the repo (screenshots shown to the Product Owner, not committed unless asked).
- **Scope:** real phone, profile build; one screenshot per state on the G1 list. States the phone reaches without Play set-up: checking, unavailable, restore-none, the Ads-section row, and ad-free through the debug override. Offer, pending and done: on the test-track build if E1–E4 are ready, else as widget-test renders of T13 shown once (no debug-only switch is added to the app). Foreground app checked before each; settings restored; build uninstalled.
- **Done when:** the Product Owner has seen the screenshots once and accepted them or named fixes, which are done here; G2 recorded. Until T16 the ar shot shows English `adFree*` text; that is expected.

### - [x] FEAT-026-T16 — Translate `adFree*` strings (es, pt, hi, id, ar) — Product Owner runs `/l10n-translate`
- **Goal:** six languages, status `AI-reviewed only`.
- **Implements:** FR-25, NFR-7 · **ADRs:** —
- **Depends on:** T15 (G2; strings final)
- **Size:** 0.5 d
- **Files:** `lib/l10n/app_{es,pt,hi,id,ar}.arb`, `docs/l10n/ai-review-log.md`, `test/privacy/privacy_copy_test.dart` (presence of every `adFree*` key in every locale).
- **Scope:** the Product Owner types `/l10n-translate <lang>` for es (es-419), pt (pt-BR), hi, id, ar (MSA, Western digits 0-9), one language at a time, vendored `localize-*` skills only. Keys, ICU syntax and the `{price}` placeholder identical to `app_en.arb`; no bidi marks in placeholders. Reviewer brief: payment, pending and error lines short and plain; ad removal only; no claim beyond C16 and C17. Only app strings go to the model. Status `AI-reviewed only`; never "native-quality" or "native-reviewed".
- **Done when:** five ARBs contain every `adFree*` key; `untranslated_messages.json` has no FEAT-026 key; `ai-review-log.md` has one entry per language with status `AI-reviewed only`; copy tests and the T13 ar 200% RTL test pass in every locale.

### - [ ] FEAT-026-T17 — Real-phone purchase test record and S5 capture — needs E1–E4, E7
- **Goal:** device evidence for every purchase path, on the release build.
- **Implements:** FR-1, FR-3, FR-8, FR-10, FR-12, FR-13, FR-14, FR-15, FR-16, FR-21, FR-22, FR-28, NFR-1, NFR-2, NFR-3, NFR-6, NFR-8, NFR-10 · **ADRs:** ADR-009
- **Depends on:** T09 (G0b), T16; **Product Owner: E1–E4, E7** (E6 optional).
- **Size:** 1.0 d
- **Files:** this file (Purchase test record and Test record rows only).
- **Scope:** release build signed with the upload key from the internal test track, licence tester, real phone. Rows of the Purchase test record below. S5: cold start with an `adFree` cache and 60 s idle, app-UID bytes from `dumpsys netstats detail` before and after (method proved in FEAT-025 V8); hostname logging only with the Product Owner's OK for the global proxy. Start-up: time to first frame, 5 runs, against the V11 baseline (NFR-1). Core flow with billing failing (AC-3.4): airplane mode cold start through pick, target, crop, compress, check, Save, Share. TalkBack on the screen with the Product Owner's OK, else semantics tests plus a recorded gap. Cut candidate (Product Owner's agreement, tech 12.3): the no-Play row on the CI image only (−0.25 d).
- **Done when:** every Purchase test record row is Pass or a recorded known limit; S5 shows zero ad-network traffic and no consent request after a confirmed purchase; start-up delta ≤ 50 ms or reported to the Product Owner as an NFR-1 decision; logcat for the runs holds only `AdFreeLog` status codes (no token, order ID, price or account); settings restored; proxy `:0` or `null`; every test build uninstalled.

### - [x] FEAT-026-T18 — `claims.md`: C16, C17, inventory, permissions, offline rows (B6, B7)
- **Goal:** the register matches what billing does.
- **Implements:** FR-24, FR-26, FR-30, NFR-4, NFR-12 · **ADRs:** ADR-009
- **Depends on:** T06, T11, T05 (D1)
- **Size:** 0.25 d
- **Files:** `docs/features/FEAT-016-on-device-privacy/claims.md` through its section 4 procedure: C16 reworded (PRD OQ-6 default) with check types (code tests T04, T07; device S5 from T17); new C17 (source scan: no WebView, no card input in the folder; manual: the sheet is Play's, from V9); data inventory row "local yes/no purchase flag, never leaves the phone through ExactSize"; permission table row for BILLING equal to T06's `aapt2` output; offline matrix rows (B7): cold start offline with an `adFree` cache (no consent, no SDK call, no slot); Buy and Restore offline (unavailable message ≤ 10 s); Change log line.
- **Done when:** every `adFree*` key's claim ID exists in the register; every C-ID has a check type; the permission table equals `aapt2 dump permissions`; the register-ID check in `privacy_copy_test.dart` passes; only `[PLACEHOLDER]` for IDs and accounts.

### - [x] FEAT-026-T19 — Privacy policy section 5 (and sections 2 and 7)
- **Goal:** the policy says what the purchase does, without placeholders in section 5.
- **Implements:** FR-29 · **ADRs:** —
- **Depends on:** T18
- **Size:** 0.125 d (about 1 h)
- **Files:** `docs/legal/privacy-policy.md`: section 5 activated (placeholder guard removed): the purchase belongs to the Google account and can be restored; ExactSize keeps only a yes/no flag on the phone and does not receive name, email, card details or purchase ID; refunds are handled by Google Play. Section 2 and section 7 one line each for the flag. Section 3 still true ("ExactSize's own code does not use the internet"); entity, email and date placeholders outside section 5 stay as they are.
- **Done when:** section 5 has no placeholder; sections 2 and 7 each name the flag; the text matches C16, C17 and the inventory row of T18 word for word where they overlap; no real price, product ID or account.

### - [ ] FEAT-026-T20 — Release checklist rows
- **Goal:** release cannot drift from what FEAT-026 promises.
- **Implements:** FR-28, FR-30, FR-1 (Play product), NFR-8 · **ADRs:** ADR-009
- **Depends on:** T17, T18
- **Size:** 0.125 d (about 1 h)
- **Files:** `docs/features/FEAT-016-on-device-privacy/claims.md` section 6: S5 row (real phone, release build, test purchase; evidence from T17); S6 row stays a debug-override capture plus the controller test (FR-28); purchase test record row pointing here; product ID const no longer `[PLACEHOLDER]` (OQ-T2); OQ-2 price and regional points set in Play Console (E5); Play product title and description promise ad removal only (FR-30); Data safety "purchase history" answer checked against Google's guidance (PRD OQ-8); OQ-8 additions to the combined compliance review (Bangladesh Bank and international cards, payout and tax, PCI-DSS reading); Billing Library version still meets Play's minimum at upload (R1).
- **Done when:** each row above exists unticked (or ticked with evidence from T17); the claims.md Change log has the line; `[PLACEHOLDER]` only.

### - [ ] FEAT-026-T21 — CI push P2 and run record — gate G-final
- **Goal:** green CI and the Product Owner's acceptance of the evidence.
- **Implements:** NFR-10, and the evidence for all rows · **ADRs:** —
- **Depends on:** T16, T17, T19, T20
- **Size:** 0.25 d
- **Files:** this file (Test record, Open items).
- **Scope:** local `flutter analyze` and `flutter test`; push **P2**. Record: build job (FEAT-016 gate markers with the billing entries, release build, 16 KB alignment), API 28 emulator job without Play (app runs, offline step, share-in, no crash), CI time against P1. Open items updated.
- **Done when:** P2 CI green with JDK 21 and recorded; the Test record holds T01–T20 rows; G-final recorded with the Product Owner's acceptance of the Open items. The feature may then go to Implemented only through the Product Owner's `/approve FEAT-026 implemented`.

## Effort reconciliation
| Tech section 12.3 line | Tech days | Tasks | Task days |
|---|---|---|---|
| Stage 7 spike V1–V14, G0 | 1.5 | T01, T09 | 1.5 |
| `BillingGateway`, `PlayBillingGateway`, fake, mapping tests | 1.0 | T02 (part), T07 (gateway part) | 1.0 |
| `AdFreeRecord`, `AdFreeCache`, `AdFreeService`, tests | 1.5 | T02 (part), T03, T04 | 1.5 |
| DI, `AdsModule`, `main.dart`, row, callback, tests | 0.5 | T08, T14 | 0.5 |
| FEAT-016 gates B1–B5, isolation, placement, entry-point tests | 0.75 | T06, T07 (isolation part) | 0.75 |
| Impeccable design pass | 0.5 | T10, T15 | 0.5 |
| Controller, screen, widget tests | 1.25 | T12, T13 | 1.25 |
| Strings, copy test, translations | 0.75 | T11, T16 | 0.75 |
| `claims.md` B6 B7, policy section 5, checklist | 0.5 | T18, T19, T20 | 0.5 |
| Real-phone purchase test record, S5 | 1.0 | T17 | 1.0 |
| CI round trips and buffer | 0.5 | T05 (D1 documents), T08 (P1 inside), T21 | 0.5 |
| **Total** | **9.75 d ≈ 2.0 pw** | **21 tasks** | **9.75 d** |

Not counted: the Product Owner's review time at G0, D1, G0b, G1, G2 and G-final; the Product Owner's set-up E1–E7; the signing-config wiring if the Product Owner asks for it (E1); an option C switch at G0 [Assumption: +1 to 1.5 d, re-estimated then]; an OQ-9 PRD change at G0b. Cut candidates (tech 12.3, Product Owner's agreement): no-Play row on the CI image only (T17, −0.25 d); E12 timer retries dropped, triggers only (T04, −0.1 d).

## Traceability
| Requirement | Tasks | Note |
|---|---|---|
| FR-1 | T07, T09, T17, T20 | No consume (isolation test); Play product non-consumable (E3) |
| FR-2 | T04, T08 | |
| FR-3 | T02, T04, T09, T17 | V4 offline answer |
| FR-4 | T04 | |
| FR-5 | T01, T02, T03 | V12 backup domain |
| FR-6 | T03, T04 | |
| FR-7 | T07, T12, T13 | |
| FR-8 | T04, T07, T09, T17 | V10 |
| FR-9 | T04, T07 | |
| FR-10 | T04, T12, T17 | |
| FR-11 | T07, T09, T11 | V4 account switch |
| FR-12 | T04, T09, T17 | V6 lag; OQ-9 at G0b |
| FR-13 | T04, T09, T12, T17 | V5 |
| FR-14 | T09, T12, T17 | V9 |
| FR-15 | T04, T09, T12, T17 | V9 |
| FR-16 | T01, T07, T12, T13, T17 | V7 |
| FR-17 | T10, T14 | |
| FR-18 | T10, T14 | `entry_point_test.dart` |
| FR-19 | T10, T13 | `placement_test.dart` |
| FR-20 | T07, T10, T13 | Folder bans in the isolation test |
| FR-21 | T01, T04, T07, T08, T17 | AC-3.4 row in T17 |
| FR-22 | T04, T13, T17 | |
| FR-23 | T03, T07, T17 | Logcat check in T17 |
| FR-24 | T01, T05, T06, T18 | D1 |
| FR-25 | T11, T16 | |
| FR-26 | T05, T18 | |
| FR-27 | T02, T04, T08 | |
| FR-28 | T05, T17, T20 | |
| FR-29 | T19 | |
| FR-30 | T10, T11, T18, T20 | |
| NFR-1 | T01, T03, T08, T17 | V11 baseline |
| NFR-2 | T04, T12, T13, T17, T18 | B7 rows |
| NFR-3 | T03, T04, T09, T17 | V10 |
| NFR-4 | T02, T07, T18 | |
| NFR-5 | T01, T06, T07 | V2 no INTERNET from billing |
| NFR-6 | T09, T10, T13, T15, T17 | TalkBack needs the Product Owner's OK |
| NFR-7 | T09, T10, T13, T15, T16 | V13 |
| NFR-8 | T17, T20 | S5 |
| NFR-9 | T04 | |
| NFR-10 | T01, T07, T08, T17, T21 | API 28 CI image |
| NFR-11 | T01, T06 | |
| NFR-12 | T11, T18 | |

Every FR-1 to FR-30 and NFR-1 to NFR-12 is traced.

**Not covered by a task (Product Owner, release work):** E1–E7; filling the Data safety form and Play Console declarations; the combined compliance review (PRD OQ-8, FEAT-025 OQ-15); the live privacy page (FEAT-025 Open item 8); the roadmap effort update (1.5 pw → about 2.0 pw).

## Open items
1. **Signing config wiring (E1):** not in tech section 2.1. Either the Product Owner wires it, or a small tech.md change adds it (git-ignored properties, `[PLACEHOLDER]` values, CI secrets). Blocks T09 and T17.
2. **FR-24 "same change" reading:** confirmed or changed at D1.
3. **FEAT-025 change:** the Ads-section row and `AdsModule` registration touch an Implemented feature; the version handling of its PRD is the Product Owner's call at D1.
4. **R2 false revoke:** unknown until V4; may trigger the OQ-9 PRD change at G0b.
5. **R1 Billing Library minimum:** checked at V1 and again at upload (T20 row).
6. **Translations:** `AI-reviewed only` after T16.
7. **Price (OQ-2, E5):** blocks release, not tasks.

## Purchase test record (FR-28; filled in by T17, procedure from T09)
_Release build from the internal test track, licence tester `[PLACEHOLDER]`, real phone. No real product ID, price, order ID, token or account; use `[PLACEHOLDER]`._

| Row | Check | Expected | Date | Result |
|---|---|---|---|---|
| P1 Buy | Buy, pay with a test instrument | Thank-you line ≤ 1 s; pick slot gone ≤ 1 s; no restart; acknowledged | | |
| P2 Cancel | Open the sheet, cancel; then Back | Screen as before, no message; Buy works | | |
| P3 Pending | Slow test instrument; complete while open; complete while closed; decline | Pending line, `notAdFree`, no second Buy; `adFree` on completion; Buy back silently on decline | | |
| P4 Refund | Refund via E7; next verification | `notAdFree`, no message; consent rules at next ad visit; lag recorded | | |
| P5 Restore | Clear data, cold start online; Restore with and without a purchase | Auto `adFree` ≤ 10 s without a tap; "No purchase found…" when none | | |
| P6 Already owned | Buy while owned and showing `notAdFree` | Restore path, thank-you, no charge | | |
| P7 Offline | `adFree` cache, airplane mode, cold start; Buy and Restore offline | `adFree` ≤ 1 s, no consent, no SDK call, no slot; unavailable message ≤ 10 s | | |
| P8 No Play | API 28 CI image; Play Store disabled on the phone (Product Owner's OK) | App runs, ads per FEAT-025, unavailable message, no reconnect loop | | |
| P9 Core flow | Billing failing; pick to Share | No billing wait, error or message | | |
| P10 S5 | `adFree`, cold start, 60 s idle | Zero ad-network bytes and no consent request | | |
| P11 Bangladesh (optional, E6) | One real purchase on a Bangladeshi Play account | Recorded outcome | | |

## Test record
_Filled in by T01, T05, T08, T09, T10, T13, T15, T16, T17 and T21 (one row per check: date, device or CI run, result). Synthetic images only. No real ID, price, account, serial, path or anything personal; use `[PLACEHOLDER]`._

| Date | Task | Check | Device / run | Result |
|---|---|---|---|---|
| 2026-12-05 | T01 | V1 plugin and Billing Library | `flutter pub add` on Flutter 3.50.1 (throwaway branch) | **Pass.** Newest resolvable `in_app_purchase_android` is **0.5.5** (requires Dart ^3.12, Flutter ≥ 3.44), pulling `com.android.billingclient:billing:9.1.0` [Fact](plugin `android/build.gradle.kts`). Google Play requires Billing Library 8 or newer for new apps and updates since 2026-08-31 [Fact](https://developer.android.com/google/play/billing/deprecation-faq), so 9.1.0 is accepted. Section 4 wrappers present in 0.5.5: `BillingClientManager` (`runWithClient`, `purchasesUpdatedStream`, `dispose`), `queryPurchases`, `queryProductDetails`, `launchBillingFlow`, `acknowledgePurchase`, `isReady`. New in 0.5.x: Billing 9 reports `billingUnavailable` (was `error`) when the Play Store is blocked by the system. Note for T07: `runWithClient` retries without limit on `serviceDisconnected`, so the gateway's 10 s timeout and dispose are required (R3). Proposed pin: **0.5.5** (exact, `in_app_purchase_platform_interface` 1.4.1 comes with it) |
| 2026-12-05 | T01 | V2 merged release manifest | Local release build with the plugin; `checkMergedManifest` output and manifest diff against the current release | **Findings for D1.** Added: `uses-permission com.android.vending.BILLING`; `queries` actions `com.android.vending.billing.InAppBillingService.BIND` and `com.google.android.apps.play.billingtestcompanion.BillingOverrideService.BIND`; activities `com.android.billingclient.api.ProxyBillingActivity` and `ProxyBillingActivityV2` (not exported); meta-data `com.google.android.play.billingclient.version`; **and Google's data-transport (CCT) logging stack**: service `com.google.android.datatransport.runtime.backends.TransportBackendDiscovery` (with meta-data `backend:com.google.android.datatransport.cct.CctBackendFactory`), service `...scheduling.jobscheduling.JobInfoSchedulerService` (`BIND_JOB_SERVICE`) and receiver `...scheduling.jobscheduling.AlarmManagerSchedulerBroadcastReceiver`, all not exported. No INTERNET or location permission added (INTERNET is already there for ads). The gate refused 6 items as designed. No new native libraries, so 16 KB alignment is unchanged. Size: profile dex +1.1 MB uncompressed; release APK delta measured in T06 once the gates pass |
| 2026-12-05 | T01 | V3 dependency closures and scan | `checkReviewedDependencies`, `flutter test test/privacy` on the throwaway branch | **Findings for D1.** Dart: `in_app_purchase_android`, `in_app_purchase_platform_interface` (reviewed-packages test refused both, as designed). Gradle (10 new modules): `com.android.billingclient:billing`, `com.google.android.datatransport:transport-api`, `transport-backend-cct`, `transport-runtime`, `com.google.android.gms:play-services-location`, `com.google.android.gms:play-services-places-placereport`, `com.google.firebase:firebase-encoders`, `firebase-encoders-json`, `firebase-encoders-proto`, `javax.inject:javax.inject` [Fact](Billing 9.1.0 POM lists datatransport and play-services-location). Whole-tree scan: no hit (`GeneratedPluginRegistrant.java` registers `InAppPurchasePlugin` without a scan match), so **B5 is not needed** |
| 2026-12-05 | T01 | V11 start-up | Real phone (reference phone), profile builds with and without the plugin, `am start -W` cold start, 7 runs each, uninstalled after | **Pass.** TotalTime median 1289 ms without, 1312 ms with the plugin (+23 ms, about 2%). Logcat after a cold start with the plugin: zero BillingClient lines, so no billing connection before the app asks. The gap from process start to `start()` is measured in T08 (needs the real `main.dart` line) |
| 2026-12-05 | T01 | V12 cache location | `path_provider_android` 2.3.1 source; `data_extraction_rules.xml`; source manifest | **Pass.** `getApplicationSupportDirectory()` is `Context.getFilesDir()` [Fact](`path_provider_android_real.dart`), the `file` domain, excluded in both cloud backup and device transfer; `allowBackup="false"` covers Android 9 to 11 |
| 2026-12-05 | T01 | V14 injectable named parameter | Throwaway module, `build_runner` | **Pass.** A `@module` method with a `@Named('store')` parameter generates `module.chosen(gh<StoreThing>(instanceName: 'store'))`; no fallback needed |
| 2026-12-05 | T01 | V7 no Google Play | Throwaway CI job, API 28 emulator image without Play (`com.android.vending` absent), debug spike test, runs 47512643203 and 47513280766 | **Fail, mitigation proposed (R3, R2).** `startConnection` answers `billingUnavailable`, no crash. But (1) `queryPurchases` through `BillingClientManager.runWithClient` answered **`ok` with 0 purchases** in 230 ms although the client was not connected: taken at face value this is a definitive "none" and would **revoke a cached `adFree`** on such a phone; (2) `queryProductDetails` never answered (our 10 s timeout fired) because `runWithClient` re-runs on `serviceDisconnected` without limit; (3) **40,793 connection attempts in 60 s** afterwards (a tight reconnect loop that keeps running after a Dart timeout); `isReady` false. Proposed mitigation inside `PlayBillingGateway` (option B kept): ask `isReady` through `runWithClientNonRetryable` before every call and map not-ready to `OwnedNoAnswer(unavailable)` / `OfferNone(unavailable)`, never trusting an `ok` from a client that is not ready; run every query through `runWithClientNonRetryable` (no automatic retry); dispose the manager on `unavailable` (already in T04). T07 adds a permanent CI integration test on the no-Play API 28 emulator that must show no false `ok`, an answer within 10 s and fewer than 5 connection attempts in 60 s. This needs a tech.md section 4 clarification (minor version) at G0 |
| 2026-12-05 | T01 | V9 partial (Play answers on a Play phone) | Real phone, debug spike test (no app on Play yet), uninstalled after | Connect plus `queryPurchases` 534 ms, answer `ok`, 0 purchases; `queryProductDetails` for a placeholder ID `ok`, 0 products; no reconnect in 60 s idle. Full V9 in T09 |
| 2026-12-05 | T01 | G0 spike review | Product Owner | **Decided: option B with the gateway fix** (ADR-009 kept; no switch to option C). Pin `in_app_purchase_android` 0.5.5 exactly. V7 mitigation becomes a tech.md 1.1 clarification (section 4: not-ready client is no answer, non-retrying calls; section 7.3: B-items as found). Spike branch deleted locally and on GitHub; spike app uninstalled; no phone setting was changed |
| 2026-12-05 | T02 | Domain seam and record | `flutter test test/ad_free test/ads test/privacy` | **Pass.** 87 tests; `ad_free_record_test` 4 tests (valid, 10 invalid forms, exact keys, staleness 23 h / 25 h / future). `test/ads/ads_isolation_test.dart` gained the PRD section 11 rule: `lib/features/ad_free/` may import only `ads/domain/ad_free.dart` (2 new self-tests). `flutter analyze` clean |
| 2026-12-05 | T03 | Cache file and log | `flutter test test/ad_free` (temp dir) | **Pass.** 5 cache and log tests: round trip with only `ad_free.json` left; corrupt, truncated, empty and non-UTF-8 files are no cache; a leftover `.tmp` from an interrupted write leaves the old record; a 1.2 s directory read and a directory error are no cache, a write error returns false; every `AdFreeOutcome` line is `exactsize.adfree outcome=<CODE>` only |
| 2026-12-05 | T04 | State machine | `flutter test test/ad_free/ad_free_service_test.dart` (fake gateway, fake cache, fake time); full `flutter test` | **Pass.** 19 service tests cover E1–E14: cache gives a state before any billing call; OK owned, OK none, error, throw and 10 s silence with no cache; no failure kind returns to `unknown`; revoke updates the file; pending-only is `notAdFree` unverified with no write; PURCHASED emits before the write; one query for concurrent triggers; retries 60/120/240 s then stop; `billingUnavailable` drops the gateway; resume at 23 h no query, 25 h and future one query, wired through `AppLifecycleListener`; no periodic timer. Mutation check: swapping emit and write, removing the retry cap or the FR-3b fallback each fails a test. Full suite 1160 passed; `flutter analyze` clean |
| 2026-12-05 | T05 | D1 FEAT-016 | Product Owner `/approve FEAT-016` | **Approved 3.0** with B1 to B7 as drafted (B5 not needed). Open at D1: FEAT-025 version handling, the FR-24 reading, re-approval of FEAT-026 tech and tasks 1.1 |
| 2026-12-05 | T05 | D1 complete | Product Owner | FEAT-026 tech and tasks 1.1 re-approved. FEAT-025: change-log note only, stays 1.2 Implemented (option a). FR-24 reading confirmed: plugin, gate entries and reviewed lists in one change (T06); claims and translations before G-final. **D1 passed** |
| 2026-12-05 | T06 | Plugin pin and gates | Local release build (`--dart-define-from-file`, ads IDs from the git-ignored file), `aapt2`, 16 KB script with the NDK `llvm-readelf`, `flutter test` | **Pass.** `in_app_purchase_android: 0.5.5` exact. `checkMergedManifest`: OK, 19 self-test mutations refused (2 new: an unknown `com.android.vending.*` permission and an unknown `com.android.vending.billing.*.BIND` query, each named with the FR-12 pointer); `checkReviewedDependencies`: OK, 103 modules. `aapt2 dump permissions` = the FEAT-025 set plus `com.android.vending.BILLING` only (the D1 set). 16 KB alignment OK for all three ABIs; no new native library. Release dex +347 KB uncompressed. Reviewed lists: 2 Dart packages, 10 Gradle modules with notes (data-transport marked network yes). B5 not needed. `flutter analyze` clean; `flutter test` 1160 passed |
| 2026-12-05 | T07 | Play gateway | `flutter test test/ad_free test/ads`; real phone with Play (no-Play test, uninstalled after); full `flutter test` | **Pass (CI part at P1).** `play_billing_gateway_test` 14 tests over every section 4 row with a fake `BillingClient`: PURCHASED with acknowledge, ack failure still purchased, pending, none / other product / unspecified, **not-ready client answering OK is `OwnedNoAnswer(unavailable)`**, 7 error codes mapped, `serviceDisconnected` not retried, 10 s timeout and throw, verbatim price, empty or missing price, launch with the product only (no account or profile ID), launch results, update stream filtered to the product, dispose ends the connection with no reconnect. Mutation: removing the ready check fails the V7 test. `ad_free_isolation_test` (plugin and token, order ID, receipt only in the gateway file; `signature` checked inside the folder only, presets use the word; no consume, obfuscated IDs, periodic timer, ads SDK, URL launcher, WebView, text field, print or public key in the folder; no core feature imports it; 15 planted violations fail) and 2 new `ads_isolation_test` self-tests (ads imports nothing from `ad_free`). `integration_test/billing_no_play_test.dart` on the phone with Play: `OwnedOk(none)` in 854 ms, 1 connection in 60 s; added to the API 28 CI job with `NO_PLAY=true`. Full suite 1176 passed; `flutter analyze` clean |
| 2026-12-05 | T08 | DI and start (local part) | `flutter test`; `app_start_test` on the real phone (uninstalled after) | **Pass locally.** `entitlementFor` covers release (store, override ignored), debug without or with an invalid override (store, OQ-T3) and debug overrides; the module passes the named store entitlement through; generated DI has `instanceName: 'store'`. On the phone `app_start_test` logs `CACHE_NONE`, then `ENTITLEMENT_UNKNOWN` (ads fail closed), then `VERIFIED_NOT_AD_FREE` after the first frame; the test now waits up to 12 s for a definitive state. Full suite 1176 passed; `flutter analyze` clean |
| 2026-12-05 | T08 | P1 CI | GitHub Actions run 47518861781, JDK 21, about 20 min | **Pass.** All three jobs green (analyze, test, release build with both gates and 16 KB alignment; native tree shaking; API 28 emulator). On the API 28 image without Play: `app_start_test` logs `CACHE_NONE` then `BILLING_UNAVAILABLE`, app runs, state `notAdFree`, no crash; `billing_no_play_test` (`NO_PLAY=true`): `OwnedNoAnswer(unavailable)` in 234 ms, offer none, launch unavailable, **1 connection attempt in 60 s** (V7 was about 40,000) |
| 2026-12-05 | T10 | Design pass (draft) | Lean impeccable on Material 3 and the Booth theme, no comps, no reviewer subagents, one round | `design.md` 0.1 Proposed: route in the explainer shell, one amber Buy key with the price in its label, outlined Restore, status as a booth notice line, notes below a divider; row with `shopping_bag_outlined` below Ad choices, hidden when ad-free; copy table with one proposed change (`adFreePayNote`: "payment details" instead of "card details"); G2 list of 9 shots. Waiting for G1 |
| 2026-12-05 | T10 | G1 | Product Owner | **Passed by delegation** ("do what you think is best"): design.md 0.2 as written, `adFreePayNote` says "payment details". G2 shots 3 to 8 come from an `integration_test` demo target with the fake gateway (option a, test code only) |
| 2026-12-05 | T11 | English strings | `flutter gen-l10n`; `flutter test test/privacy`; full suite | **Pass.** 13 `adFree*` keys in `app_en.arb` (copy as accepted at G1; `adFreeBuy` with a String `{price}`); `@description` cites C16 (`adFreeBenefit`, `adFreeDone`) and C17 (`adFreePayNote`). C17 row added to `claims.md` 0.6 now (B6, approved at D1) so the register-ID test passes. Copy test: `adFree` keys join the banned-phrase check; new test for sentence length, claim IDs, one placeholder, no network words and no overpromise (premium, unlock, lifetime, limited, secure and similar) with a self-test. Other languages fall back to English until T16 (`untranslated_messages.json`). Full suite 1178 passed |
| 2026-12-05 | T12 | Screen controller | `flutter test test/ad_free/remove_ads_controller_test.dart` (real service, fake gateway, fake time) | **Pass.** 12 tests: checking then offer with the price verbatim (a Bengali taka string); empty price, no product or no answer is unavailable with Restore enabled; a hanging Play ends at 10 s (offer if the price loaded, else unavailable); pending hides Buy; already ad-free opens in done; cancel returns to the offer with no message; error line cleared by the next tap; pending then purchased; already owned runs a restore to done; launch unavailable or error lines; Restore found, none, pending, no answer; a purchase finished elsewhere shows done; keys disabled while a call runs. Auto-disposed provider, so each opening checks Play again (E14) |
| 2026-12-05 | T13 | Remove-ads screen | `flutter test test/ad_free/remove_ads_screen_test.dart test/ads/placement_test.dart` | **Pass.** 7 widget tests: offer (title, benefit, Buy with the isolated price, Restore, both notes; no `AdSlot`, text field or image; Buy 56 dp, tap-target guideline), checking (progress line, no Buy, Restore enabled), pending, done and unavailable lines with Buy and Restore shown or hidden per design, restore-none and purchase-error lines (the next line replaces the last), one live region and the Buy label read with price and currency, Back returns with no message, Arabic at 200% on 360x640 right to left with the price whole and the label not truncated. `placement_test`: `lib/features/ad_free/` joins `photoScreenDirs`; a planted slot in the screen fails. `BoothDialog.quiet` accepts a null callback (disabled key) |
| 2026-12-05 | T14 | Row and entry point | `flutter test test/ads/ads_section_test.dart test/ad_free/entry_point_test.dart test/features/privacy`; full suite | **Pass.** `AdsSection` gains an optional `onRemoveAds` callback (no import from `ad_free`): the row is shown for `notAdFree` and `unknown`, directly below Ad choices and above the policy link, 56 dp, one tap calls the callback once; hidden for `adFree` (Ad choices reads `adsRemoved`); no callback, no row. `privacy_screen.dart` passes `RemoveAdsScreen.open(context)`. `entry_point_test`: exactly one opening of the screen outside its folder, in the explainer, and the Remove-ads strings only in the folder and the Ads section (3 planted violations fail). Pick → explainer → Remove ads is 2 taps (widget test). `ads_isolation_test` passes |
| 2026-12-05 | T15 | Screenshots (G2 pending) | Reference phone, debug build of `integration_test/remove_ads_demo.dart` (scripted gateway, test code only, G1 option a), state written with `run-as`, foreground checked before each shot, uninstalled after; no phone setting changed (200% set inside the demo) | 9 shots: Ads section not ad-free (Ad choices, Remove ads, policy link), Ads section ad-free (no row, `adsRemoved`), checking, offer (amber key with an illustrative BDT 120.00 price, not the real price), pending, done, unavailable, restore none, Arabic at 200% (right to left, price whole; English text and full stops on the left until T16). Shown to the Product Owner; not committed |
| 2026-12-05 | T15 | G2 | Product Owner | **Accepted**: all 9 screenshots, no fixes |
| 2026-12-05 | — | E1 to E7 deferred | Product Owner | Play Console set-up (developer account, payments profile, upload key, internal test track, `remove_ads` product, licence testers, refunds) deferred; step-by-step guide in `docs/release/play-console-setup.md`. T09, T17 and T21 wait for it; T16, T18, T19 and T20 go on |
| 2026-12-05 | T18 | Claims register | `claims.md` 0.7; `flutter test test/privacy` | **Pass.** C16 reworded (OQ-6) with FEAT-026 code tests, the S5 device check (pending T17) and the 10 s first-start limit; C17 checks named (V9 pending); inventory rows for the purchase flag and the Billing Library diagnostic logger [Hypothesis]; BILLING row, the permission table equals the T06 `aapt2` output; offline rows (B7) pending T17. Every `adFree*` claim ID (C16, C17) has a register row with a check type; register-ID test passes; no real IDs |
| 2026-12-05 | T19 | Privacy policy | `docs/legal/privacy-policy.md` 0.2 | **Pass.** Section 5 "Removing ads (one-time purchase)" active, no placeholder: C16 sentence word for word with the first-start limit, C17 (Google Play handles the payment; ExactSize never sees payment details), the yes/no flag as in the inventory row, Restore and refunds through Google Play, the Billing Library's diagnostics. Short version, section 2 and section 7 each name the purchase or flag. Section 3 ("ExactSize's own code does not use the internet") still true. Entity, email, address and date placeholders outside section 5 unchanged |

## Instructions for Claude Code
- Read `prd.md`, `tech.md`, ADR-009, ADR-001 and ADR-008 before starting a task.
- Implement only the current task, in order; tick its checkbox, commit, and add a line to `docs/CHANGELOG.md` when done. Push only at P1 (T08) and P2 (T21); run `flutter analyze` and `flutter test` locally first; CI uses JDK 21.
- Gates: only T02–T04 may run before G0; nothing from T06 on before D1; no visible UI work (T11–T15) before G1; T16 only after G2; stop at every failing gate and report to the Product Owner.
- The one allowed skip: T09 and T17 wait for the Product Owner's E1–E4 (and E7). If they are not ready, continue with the next task that does not depend on them and return; T18–T21 still wait for T17.
- UI rule: before designing or building any real UI screen, stop and tell the Product Owner. T10 is that stop. impeccable runs lean: no image comps, no reviewer subagents, one round, one screenshot per key state.
- Never loosen a FEAT-016 gate beyond what D1 approved.
- Never set a PRD, tech, tasks or ADR status to Approved, Rejected, Implemented or Superseded; T05 sets `Under Discussion` only.
- Translations only through `/l10n-translate <lang>` typed by the Product Owner, status `AI-reviewed only`.
- Devices: the real phone, serial never written; restore every changed setting; uninstall every test build.
- Privacy: no token, order ID, price, account or device ID in code logs, docs or records; `[PLACEHOLDER]` for every ID or credential; test instruments only, never a real card.
- If a requirement is unclear or wrong, stop and propose a PRD change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft (Proposed). 21 tasks, 9.75 d, gates G0, D1, G0b, G1, G2, G-final |
| 1.0 | 2026-12-05 | Approved by the Product Owner. Open items 1 (signing config wiring), 2 (FR-24 reading) and 3 (FEAT-025 versioning) stay open: 1 before T09, 2 and 3 at D1 |
| 1.1 | 2026-12-05 | After G0: T01 ticked with option B and pin 0.5.5; T07 gains the no-Play integration test in the API 28 CI job and the not-ready and no-retry mapping checks (tech 1.1, V7). Re-approved by the Product Owner 2026-12-05 |
