---
id: FEAT-026-TECH
title: Paid ad-free upgrade (one-time purchase) — Technical Plan
status: Under Discussion
version: 1.1
updated: 2026-12-05
links: [FEAT-026, ADR-009, ADR-001, ADR-006, ADR-007, ADR-008, FEAT-025, FEAT-025-TECH, FEAT-016, FEAT-016-CLAIMS, FEAT-019, PRIVACY-POLICY]
---

# FEAT-026 — Technical Plan

## 1. Summary
One new folder, `lib/features/ad_free/`, holds all billing code. One class, `AdFreeService`, implements FEAT-025's `AdFreeEntitlement` [Fact](lib/features/ads/domain/ad_free.dart): it reads a tiny local cache at start (≤ 1 s), reports it, and verifies with Google Play after the first frame and on a few triggers, never by polling. Google Play is reached only through a store-neutral `BillingGateway` whose single implementation wraps `in_app_purchase_android` (ADR-009, Approved); purchase tokens never leave that one file.

A first start with no cache reports `notAdFree` (unverified, not saved) at the earlier of a Play error or N = 10 s, which closes FEAT-025 CR-5 without touching FEAT-025's fail-closed rule. A Remove-ads route, opened from one new row in the explainer's Ads section, buys and restores; it is a real screen and needs the lean impeccable pass before it is built.

The rest is the FEAT-016 change procedure for one new permission (`com.android.vending.BILLING` [Hypothesis]), a billing `queries` entry and new reviewed list entries, plus isolation, placement and one-entry-point source tests.

## 2. Architecture impact

### 2.1 New and changed files
| Path | New / changed | Purpose |
|---|---|---|
| `lib/features/ad_free/domain/billing_gateway.dart` | New | Store-neutral interface and result enums (section 4). Pure Dart. |
| `lib/features/ad_free/domain/ad_free_record.dart` | New | Cache record: parse, encode, validity, 24 h staleness rule. Pure Dart. |
| `lib/features/ad_free/data/play_billing_gateway.dart` | New | The only file that imports `in_app_purchase_android`. Maps Play codes to section 4 enums, holds tokens in memory, acknowledges. |
| `lib/features/ad_free/data/ad_free_cache.dart` | New | Reads and writes the cache file (section 5) with `dart:io` and `path_provider` (already a dependency [Fact](pubspec.yaml)). |
| `lib/features/ad_free/data/ad_free_service.dart` | New | `AdFreeService implements AdFreeEntitlement`: state machine, N-s bound, triggers, single-flight verification, purchase updates. |
| `lib/features/ad_free/data/ad_free_module.dart` | New | DI: `@lazySingleton AdFreeService`; `@Named('store') AdFreeEntitlement` pointing at it. |
| `lib/features/ad_free/data/ad_free_log.dart` | New | Enum-only status log, same pattern as `AdsOutcomeLog` (FR-23). |
| `lib/features/ad_free/presentation/remove_ads_controller.dart` | New | Riverpod `Notifier` for the screen (section 2.4). |
| `lib/features/ad_free/presentation/remove_ads_screen.dart` | New | The route; `RemoveAdsScreen.open(context)` is the only way in (FR-17, FR-18). Built after the impeccable pass. |
| `lib/features/ads/data/ads_module.dart` | Changed (FEAT-025) | `entitlementFor` takes the `@Named('store')` entitlement: release returns it; debug returns `FixedAdFree` if `EXACTSIZE_ADS_ENTITLEMENT` is set, else the store one (FR-2, FR-27; OQ-T3). |
| `lib/features/ads/presentation/ads_section.dart` | Changed (FEAT-025) | Optional `onRemoveAds` callback; one "Remove ads" row directly below Ad choices while the entitlement is not `adFree` (FR-17). The ads folder still imports nothing from `ad_free`. |
| `lib/features/privacy/presentation/privacy_screen.dart` | Changed | Passes `onRemoveAds: () => RemoveAdsScreen.open(context)` (the single navigation, FR-18). |
| `lib/main.dart` | Changed | One line after `configureDependencies()`: `unawaited(getIt<AdFreeService>().start())` (cache read only; billing waits for the first frame). |
| `pubspec.yaml` | Changed | `in_app_purchase_android: 0.5.5` (exact pin, G0; pulls Billing Library 9.1.0) (ADR-009). |
| `lib/l10n/app_en.arb` (+ 5 languages) | Changed | About 13 `adFree*` keys (PRD section 8), `@description` with claim IDs. |
| `android/app/build.gradle.kts`, `android/app/reviewed_dependencies.txt`, `tool/privacy/reviewed_packages.txt` | Changed | FEAT-016 gate entries (section 7.3). |
| `test/ads/ads_isolation_test.dart`, `test/ads/placement_test.dart` | Changed | `ad_free` may import only `ads/domain/ad_free.dart`; `lib/features/ad_free/` joins `photoScreenDirs` (FR-19). |
| `test/ad_free/*` | New | Section 8.1. |
| `docs/features/FEAT-016-on-device-privacy/claims.md`, `docs/legal/privacy-policy.md`, release checklist | Changed (Stage 7 tasks) | C16, C17, inventory row, permission table, S5, S6, purchase test record, policy section 5 (FR-26, FR-28, FR-29). |

### 2.2 Dependency direction
```
main.dart ──start()──▶ ad_free/data/AdFreeService ──▶ ad_free/domain/BillingGateway ◀── PlayBillingGateway ──▶ in_app_purchase_android
                              │ implements
                              ▼
                 ads/domain/AdFreeEntitlement ◀── ads/data/AdsModule (@Named('store') injected) ◀── AdsController (unchanged)
privacy_screen.dart ──onRemoveAds──▶ ads/presentation/AdsSection (row)      privacy_screen.dart ──▶ RemoveAdsScreen.open
```
- `ad_free` imports from `ads` only the domain interface, as the PRD allows [Fact](prd.md, section 11). `ads` imports nothing from `ad_free`: the store entitlement reaches `AdsModule` by DI name, and the row navigates through a callback. `test/ads/ads_isolation_test.dart` keeps both rules.
- No core feature (pick, target, crop, compression, preview, export, presets) imports `ad_free` (FR-21; source test).
- `AdsController` is unchanged: it already reads `current`, listens to `changes`, and starts consent only on `notAdFree` [Fact](lib/features/ads/presentation/ads_controller.dart, `start`, `_onEntitlement`).

### 2.3 `AdFreeService` state machine (FR-2 to FR-6, FR-8 to FR-13, FR-15, FR-22)
Internal fields: `state` (starts `unknown`), `verified` (a definitive Play answer or a valid cache backs `state`), `verifiedAt` (from the cache or the last OK answer), `pending` (for the screen), `inFlight` (one query at a time), `retries` (this process).

The only setter is `_set(s)`: it ignores `unknown` after the first definitive state (FR-4) and emits on the broadcast `changes` stream only when the value changes (FR-2). `changes` never errors; every gateway call is already mapped to an enum.

| # | Event | Condition | Result | Cache |
|---|---|---|---|---|
| E1 | `start()` (from `main`) | — | Read cache with a 1 s cap; start the N timer (10 s from `start()`, OQ-T6); after `WidgetsBinding.instance.waitUntilFirstFrameRasterized` [Assumption: available in 3.50.1] run E4 | — |
| E2 | Cache read | valid record | `_set(record.state)`, `verified = true` (FR-3a, AC-7.1) | — |
| E3 | Cache read | missing, unreadable, unknown version, slow | stay `unknown` | — |
| E4 | `verify()` | `inFlight` | join the running query (FR-9) | — |
| E5 | Query answer | OK, product PURCHASED | `_set(adFree)`; acknowledge unacknowledged purchases (fire and forget) (FR-8) | write `adFree`, now |
| E6 | Query answer | OK, product absent | `_set(notAdFree)` (FR-12 revoke is the same path, silent) | write `notAdFree`, now |
| E7 | Query answer | OK, product only PENDING | `pending = true`; if `unknown` then `_set(notAdFree)` unverified (OQ-T8); else no change (FR-13) | untouched (FR-6) |
| E8 | Query answer | error, unavailable, timeout, throw | if `unknown` then `_set(notAdFree)` unverified (FR-3b); schedule retry (E12) | untouched (FR-6, AC-3.3, AC-5.3) |
| E9 | N timer fires | still `unknown` | `_set(notAdFree)` unverified; the running query keeps going and may still give E5 (AC-7.6) | untouched |
| E10 | Purchase update | PURCHASED for the product | `_set(adFree)` at once (≤ 1 s, FR-22), then acknowledge | write `adFree` (after the emit) |
| E11 | Purchase update | PENDING / cancelled / error / already owned | screen only: pending note, nothing, error line, or run E4 as restore (FR-13, FR-14, FR-15) | untouched |
| E12 | Retry after E8 | app open | 60 s, then 120 s, then 240 s; at most 3 timer retries per process, then triggers only (FR-9e; OQ-T4) | — |
| E13 | App resumed | `verifiedAt` older than 24 h, or in the future, or never | E4 (FR-9b) | — |
| E14 | Screen opened / Restore tapped | — | E4 (FR-9c, FR-9d); Restore maps the answer to a message (FR-10) | per E5 to E8 |

Consequences, each covered by a unit test: `unknown` lasts at most until E2 (cache) or the earlier of E5 to E9 (no cache), so ≤ N s (FR-3); a revoke needs an OK answer, never an error (AC-5.3); a mid-session purchase emits before any disk write (FR-22); writes are serialised in one `Future` chain so a purchase update and a query cannot interleave (last definitive answer wins, PRD section 9).

**Not done here:** FEAT-025 gets no timeout and no new state (FR-4). A paying user whose Play answers after N s on a first start with no cache can see ads until the answer arrives, then the slot goes within 1 s and the SDK stays loaded until the process ends: the documented leak window (PRD section 9, OQ-4).

### 2.4 Verification cadence (FR-9, NFR-9)
| Trigger | When | Timeout |
|---|---|---|
| Cold start | After the first frame is rasterised | Remaining N s if no cache, else 10 s |
| Resume | `AppLifecycleListener.onResume` (pattern already used in `pick_controller.dart` [Fact]) and `verifiedAt` stale (> 24 h [Assumption]) or in the future | 10 s |
| Screen open | Each `RemoveAdsScreen` open, together with the product details query | 10 s (AC-1.4) |
| Restore | Each tap; idempotent | 10 s |
| After failure | E12 back-off, max 3 per process | 10 s |

No `Timer.periodic`, no loop; the gateway is created lazily at the first verification and disposed after a `billingUnavailable` answer, so the plugin's automatic reconnect [Fact](ADR-009, Context) cannot spin on a phone without Play.

### 2.5 Remove-ads screen (UI; impeccable pass first)
This is a real screen. Per CLAUDE.md and the Product Owner decision of 2026-11-20, the builder stops before building it and runs one lean impeccable pass on Material 3 (no comps, no reviewer subagents), then verifies with one emulator screenshot per key state.

Content is fixed by FR-20: title, one benefit sentence, price and Buy, Restore purchase, one payment sentence, one account sentence, and a status area. No ad view, link, WebView, form field or user image (FR-19, FR-20).

`RemoveAdsController` (Riverpod `Notifier`) states and what the screen shows:

| State | Shown | Buy | Restore |
|---|---|---|---|
| `checking` | `adFreeChecking` (at most 10 s, NFR-2) | hidden | enabled |
| `offer(price)` | `adFreeBuy(price)`, price in a bidi isolate (`'⁨$price⁩'`, as in `outcome_messages.dart` [Fact]) | enabled | enabled |
| `pending` | `adFreePending` | hidden (AC-4.5) | enabled |
| `done` | `adFreeDone` | hidden | hidden |
| `unavailable` | `adFreeUnavailable` (no price, empty price, any error) | hidden | enabled |
| transient after Restore | `adFreeRestoreNone` or `adFreeUnavailable` | as before | enabled |
| transient after a failed purchase | `adFreeError` | as before | enabled |

Cancel or Back from Google Play's sheet returns to the prior state with no message (FR-14). The status area is a `Semantics(liveRegion: true)` that announces each change once (AC-9.3); targets ≥ 48 dp; the layout is checked at Arabic, 200% font, 360x640 (AC-9.2). The screen subscribes to `AdFreeService.changes`, so a purchase finished anywhere shows `done`.

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `BillingGateway` | domain | Store-neutral calls and enums; no tokens, no Play types | New |
| `AdFreeRecord` | domain | Cache record, validity, staleness | New |
| `PlayBillingGateway` | data | `in_app_purchase_android` wrapper; timeouts; acknowledge; token in memory only | New |
| `AdFreeCache` | data | Atomic file read and write | New |
| `AdFreeService` | data | `AdFreeEntitlement` implementation, state machine, triggers | New |
| `AdFreeModule`, `AdsModule` | data (DI) | Release registration of the store entitlement; debug override kept | New / changed |
| `RemoveAdsController` | state | Screen state, buy, restore | New |
| `RemoveAdsScreen` | UI | Route, one entry point | New |
| `AdsSection` | UI | "Remove ads" row through a callback | Changed |

## 4. API contracts
No HTTP API and no backend. The Dart contracts:

```dart
// lib/features/ad_free/domain/billing_gateway.dart (store-neutral; names final at implementation)
enum Ownership { purchased, pending, none }                 // for the one configured product
sealed class OwnedQuery { }                                 // OwnedOk(Ownership) | OwnedNoAnswer(BillingFailure)
enum BillingFailure { unavailable, serviceError, network, developerError, timeout, other }
sealed class Offer { }                                      // OfferOk(String formattedPrice) | OfferNone(BillingFailure?)
enum LaunchResult { sheetShown, alreadyOwned, unavailable, error }
enum PurchaseUpdate { purchased, pending, cancelled, alreadyOwned, error }

abstract interface class BillingGateway {
  Future<OwnedQuery> queryOwned();      // OK only when Play says OK; acknowledges PURCHASED + unacknowledged inside
  Future<Offer> loadOffer();            // formatted price string exactly as Play returns it (FR-7)
  Future<LaunchResult> launchPurchase();// no obfuscated account or profile IDs (FR-11)
  Stream<PurchaseUpdate> get updates;   // product-filtered; other product IDs ignored (section 8 of the PRD)
  void dispose();
}
```

Mapping inside `PlayBillingGateway` [Hypothesis: Play response and state names as in the Billing Library; confirmed in V4, V5, V9]:

| Play result | Gateway result |
|---|---|
| `OK` + purchase of the product with state PURCHASED | `OwnedOk(purchased)`; if not acknowledged, `acknowledgePurchase` (errors ignored, retried next query) |
| `OK` + only PENDING | `OwnedOk(pending)` |
| `OK` + none, or only other product IDs, or unspecified state | `OwnedOk(none)` |
| `BILLING_UNAVAILABLE`, `SERVICE_UNAVAILABLE`, `SERVICE_DISCONNECTED`, `NETWORK_ERROR`, `DEVELOPER_ERROR`, `ERROR`, `FEATURE_NOT_SUPPORTED`, timeout, throw | `OwnedNoAnswer(...)` |
| launch: `ITEM_ALREADY_OWNED` | `LaunchResult.alreadyOwned` (service runs restore, FR-15) |
| update: `USER_CANCELED` | `PurchaseUpdate.cancelled` (no message, FR-14) |

Every gateway call is wrapped in `timeout(10 s)` and `try/catch` (FR-21). The gateway never calls consume (FR-1) and never logs or returns a token, order ID, signature or original JSON (FR-23).

**Phones without a working Play connection (V7, G0 2026-12-05).** On an API 28 image without Google Play, `runWithClient(queryPurchases)` answered `ok` with no purchases although the client never connected, `runWithClient` re-ran a call on `serviceDisconnected` without limit, and the manager made about 40,000 connection attempts in 60 s [Fact](tasks.md Test record, T01 V7). So the gateway: (1) asks `isReady` through `runWithClientNonRetryable` before every call and maps a client that is not ready to `OwnedNoAnswer(unavailable)`, `OfferNone(unavailable)` or `LaunchResult.unavailable`, whatever the call itself would answer; (2) makes every call through `runWithClientNonRetryable`, never `runWithClient`, so `serviceDisconnected` becomes `OwnedNoAnswer(serviceError)` instead of a retry; (3) is disposed by the service after `unavailable` (T04). A CI integration test on the no-Play API 28 emulator checks: no `OwnedOk` answer, an answer within 10 s, fewer than 5 connection attempts in 60 s.

## 5. Data model
**Local only. No server.**

- **File:** `<getApplicationSupportDirectory()>/ad_free.json` (app-private).
- **Backup:** app data is excluded from cloud backup and device transfer for every domain by the existing gate [Fact](android/app/build.gradle.kts, `CheckMergedManifest`, "Backup is not disabled" check), so the file never reaches a new phone; restore goes through Play (FR-5). V12 confirms the directory sits in an excluded domain.
- **Content, exactly three fields:**

```json
{"v": 1, "state": "adFree", "verifiedAt": 0}
```
  `v` is the format version, `state` is `adFree` or `notAdFree`, and `verifiedAt` is milliseconds since epoch of the last definitive answer (the `0` above is an example value). No token, order ID, account, price or device ID (FR-5).
- **Validity:** valid only if `v == 1` and `state` is one of the two values; anything else (missing file, bad JSON, other version, extra I/O error) counts as no cache, silently (FR-3, FR-5). A `verifiedAt` in the future is valid for the state but triggers verification (PRD section 8). There is no expiry (AC-3.2).
- **Writes:** only on E5, E6 or E10, through a temp file and `rename`, serialised in one chain (NFR-3).
- **Migration:** none (first version). A future `v: 2` reader treats `v: 1` explicitly or as no cache.
- **Why not SharedPreferences:** it would add a package to the reviewed lists for three fields that `dart:io` plus `path_provider` already handle.

## 6. Integrations
| Integration | What it does | Data leaving the device through ExactSize's code |
|---|---|---|
| Google Play Billing via `in_app_purchase_android` (ADR-009) | Product details, purchase sheet, owned-purchase query, acknowledge | None. Calls go to the on-device Play Store app over IPC; Play talks to Google under Google's terms [Hypothesis]. ExactSize opens no socket (NFR-5). |
| FEAT-025 | Reads `current` and `changes` | Nothing about the purchase reaches the ad SDK or consent platform (FR-23) |
| Play Console (external) | One managed in-app product `[PLACEHOLDER: product ID]`, price points `[PLACEHOLDER: price]`, internal test track, licence testers `[PLACEHOLDER]` | Configuration by the Product Owner; nothing in the repo |

The product ID is not a secret (it is visible in any APK [Assumption]); it is a `const` in `play_billing_gateway.dart`, set by the Product Owner when the Play product exists (OQ-T2). A release checklist row blocks release while it still holds the placeholder.

## 7. Security & privacy

### 7.1 Money, PCI-DSS, Bangladesh Bank
- No card field, form or WebView; Google Play's own sheet takes the payment [Hypothesis: it runs outside the app's UI, V9 observes it]. No card data reaches ExactSize, so the app's PCI-DSS scope is nil [Assumption](prd.md, section 10), to be confirmed in the combined review (PRD OQ-8).
- No merchant credential, licence key or secret ships in the app (NFR-4). Play's purchase signature is not verified on the device: there is no server, and a client-side check adds a key without real protection; a rooted phone can edit the cache, which the PRD accepts (NFR-4, OQ-7).
- Bangladesh Bank: nothing in the app engages it; the three PRD flags (international card limits, payouts, tax) are outside the code and go to the combined review (PRD section 10). Spike V4 includes one real purchase on a Bangladeshi Play account if the Product Owner can arrange it.

### 7.2 Personal data and logging
- Stored: the three cache fields only (FR-5). In memory only, inside `PlayBillingGateway`: purchase tokens, for the acknowledge call (FR-23).
- Logs: `AdFreeLog` prints enum names only, for example `billing_unavailable`, `verify_ok_owned`, `ack_failed` (FEAT-016 FR-18 pattern). Never a token, order ID, price, account or exception text.
- No obfuscated account or profile ID is set (FR-11). No analytics (FR-23).

### 7.3 FEAT-016 change requests (each through FEAT-016 FR-12, Product Owner approval and a FEAT-016 change-log line; FR-24)
| ID | FEAT-016 item | Expected change | Test or gate change |
|---|---|---|---|
| B1 | FR-8 permission allow-list | `com.android.vending.BILLING` [Hypothesis, V2]: "FEAT-026: Google Play Billing; IPC to the Play Store app, no network by ExactSize" | `CheckMergedManifest.reviewed` map, one entry |
| B2 | F2 `queries` | Found (V2): `action:com.android.vending.billing.InAppBillingService.BIND` and `action:com.google.android.apps.play.billingtestcompanion.BillingOverrideService.BIND` (Play's billing test companion app), both declared by the Billing Library | `reviewedQueries` entries |
| B3 | F2 components | Found (V2): activities `com.android.billingclient.api.ProxyBillingActivity` and `ProxyBillingActivityV2` (not exported; no gate change). **Needed:** Google's data-transport logging stack from the Billing Library: services `com.google.android.datatransport.runtime.backends.TransportBackendDiscovery` (meta-data `backend:com.google.android.datatransport.cct.CctBackendFactory`) and `com.google.android.datatransport.runtime.scheduling.jobscheduling.JobInfoSchedulerService` (`BIND_JOB_SERVICE`), receiver `com.google.android.datatransport.runtime.scheduling.jobscheduling.AlarmManagerSchedulerBroadcastReceiver`; all not exported | Service and receiver allow-list entries |
| B4 | FR-10 lists | Found (V3). Dart: `in_app_purchase_android`, `in_app_purchase_platform_interface`. Gradle (10): `com.android.billingclient:billing`; `com.google.android.datatransport:transport-api`, `transport-backend-cct`, `transport-runtime`; `com.google.firebase:firebase-encoders`, `firebase-encoders-json`, `firebase-encoders-proto`; `com.google.android.gms:play-services-location`, `play-services-places-placereport`; `javax.inject:javax.inject`. Notes: billing "IPC to the Play Store app; purchase state in memory; permission BILLING"; data-transport "network: yes, Google's diagnostic logging for the Billing Library over the INTERNET permission the ads build already declares [Hypothesis: content is billing-library usage and error events, no app data]"; location modules "no permission added (V2); not called by ExactSize" | `reviewed_packages.txt`, `reviewed_dependencies.txt` |
| B5 | FR-9 source scan | Not needed (V3): the whole-tree scan passes with the plugin, `GeneratedPluginRegistrant.java` included | None |
| B6 | `claims.md` | C16 reworded (PRD OQ-6 default); new C17; inventory row "local yes/no purchase flag"; permission table row for BILLING; release checklist S5 (real phone, test purchase), S6 (stays a debug-override capture), purchase test record | `privacy_copy_test` key list gains the claim-bearing `adFree*` keys (FR-25) |
| B7 | FR-14 offline matrix | Rows: cold start offline with an `adFree` cache (no consent, no SDK call, no slot); Buy and Restore offline (unavailable message ≤ 10 s) | Manual matrix |

FEAT-016's network claims change only by naming one more Google component: billing itself is IPC to the Play Store app, but the Billing Library brings Google's data-transport logger, which may send diagnostic events to Google over the INTERNET permission the ads build already declares [Fact](V2, V3; Billing Library 9.1.0 POM) [Hypothesis: content is billing-library usage and errors; no photo, file or form data, which ExactSize never passes to billing]. No new permission besides BILLING; no location permission. B6 adds this to the data inventory and the privacy policy names Google Play's billing diagnostics (T18, T19).

## 8. Requirement coverage
| Req | How it is met | Verified by |
|---|---|---|
| FR-1 | One product ID constant; gateway filters by it; no consume call anywhere | Isolation test bans `consume`; gateway unit test |
| FR-2 | `AdFreeService implements AdFreeEntitlement`; `current` is a field; `changes` is a broadcast stream that never errors and emits on change only; release `AdsModule` returns it | Service tests; `ads_module` test |
| FR-3 | E2, E3, E8, E9; N timer 10 s; no-cache definitions in `AdFreeRecord` | `fake_async` tests: cache → definitive ≤ 1 s; no cache + OK; no cache + error; no cache + silence → `notAdFree` at 10 s, not written |
| FR-4 | `_set` ignores `unknown` after the first definitive value; gateway failures map to enums | Test: definitive, then every failure kind, never `unknown` |
| FR-5 | Three-field file, app-private, backup-excluded; invalid → no cache | Cache tests (corrupt, unknown version, extra fields ignored, exact key set); V12 |
| FR-6 | Writes only in E5, E6, E10 | Test per non-definitive event: file unchanged |
| FR-7 | `Offer.formattedPrice` shown verbatim in an isolate; empty → `unavailable` | Controller and widget tests |
| FR-8 | Grant only on PURCHASED; acknowledge after the emit; retried at every query | Gateway test with fake wrapper: ack called; ack failure keeps `adFree` |
| FR-9 | Section 2.4 triggers; single flight; E12 bounded back-off; no periodic timer | Tests: concurrent triggers → one query; resume at 23 h vs 25 h vs future; isolation test bans `Timer.periodic` |
| FR-10 | Restore = E14 with message mapping | Controller tests: found, none, no answer |
| FR-11 | No account or profile ID set; `adFreeAccountNote` on the screen; `adsRemoved` unchanged | Isolation test bans `obfuscated`; V4 account switch |
| FR-12 | E6 silent revoke | Test: cached `adFree` + OK none → `notAdFree` emitted, file updated, no UI call |
| FR-13 | E7, E11; Buy hidden while pending | Tests; V5 |
| FR-14 | `cancelled` → previous state, no message | Controller test |
| FR-15 | `alreadyOwned` → restore path, thank-you | Controller test; V9 |
| FR-16 | `unavailable` state ≤ 10 s; Restore stays; one message, no dialog | Widget test with a hanging fake; V7 |
| FR-17 | Row in `AdsSection` below Ad choices when not `adFree` (Ad choices row already shows `adsRemoved` when `adFree` [Fact](ads_section.dart)); route via `MaterialPageRoute`; pick → privacy → row = 2 taps | `ads_section` widget test |
| FR-18 | Only `privacy_screen.dart` calls `RemoveAdsScreen.open(`; `adFree*` keys used only in `ad_free/` and `ads_section.dart` | New `entry_point_test.dart` (counts = 1) |
| FR-19 | `lib/features/ad_free/` in `photoScreenDirs`; widget test with a synthetic photo loaded: no `AdSlot` or ad widget in any state | `placement_test.dart`; screen widget test |
| FR-20 | Fixed content list; no `url_launcher`, WebView or `TextField` in the folder | Isolation test; widget test |
| FR-21 | Billing starts after the first frame; all calls timed and caught; no core feature imports `ad_free` | Isolation test; AC-3.4 manual row with a throwing fake via debug build |
| FR-22 | E10 emits before writing | Test: emit within the same microtask turn as the update |
| FR-23 | Tokens only inside the gateway; enum log; no network code | Isolation test: `purchaseToken`, `orderId`, `originalJson`, `signature` only in the gateway file; no `google_mobile_ads` import; FEAT-016 scan |
| FR-24 | Section 7.3 B1 to B7 in the same change as the dependency | Gradle gates, `flutter test`, FEAT-016 change log |
| FR-25 | Keys in `app_en.arb` with claim IDs; `/l10n-translate` per language; price as ICU placeholder | `privacy_copy_test`, l10n checks |
| FR-26 | B6 | `privacy_copy_test` register check |
| FR-27 | `BillingGateway` fake; override kept in debug; test list in 8.1 | Tests |
| FR-28 | S5 real-phone capture with a test purchase; S6 unchanged; purchase test record | Release checklist |
| FR-29 | Policy section 5 activated, sections 2 and 7 one line each | Doc task; checklist |
| FR-30 | Interface exposes only `AdFreeState`; strings promise ad removal only | Copy review; no other unlock code |
| NFR-1 | Cache read off the UI thread, capped at 1 s; billing after first frame | V11 start-up trace before and after |
| NFR-2 | Cache serves every state offline; 10 s caps | Offline matrix (B7) |
| NFR-3 | Atomic writes; next query re-finds PURCHASED after a kill | Tests; V10 manual |
| NFR-4 | No secret; no client licence check; tamper accepted | Isolation test bans `BEGIN PUBLIC KEY` and signature checks in the folder |
| NFR-5 | No socket in ExactSize code; IPC only | FEAT-016 scan; V2 |
| NFR-6 | ≥ 48 dp; live region; price read with currency; not colour-only | Widget semantics test; TalkBack manual |
| NFR-7 | Six languages; isolate around the price; ar 200% 360x640 | Widget test; screenshot |
| NFR-8 | FEAT-025 already enforces it; S5 capture | Capture |
| NFR-9 | One query per trigger; bounded retries | Tests (FR-9) |
| NFR-10 | minSdk 28 [Fact](build.gradle.kts); no-Play path = `unavailable` | V7 on the CI API 28 image |
| NFR-11 | One plugin, exact pin, reviewed lists | `pubspec.yaml`; B4 |
| NFR-12 | `@description` claim IDs; check types in `claims.md` | `privacy_copy_test` |

### 8.1 Tests (new, `test/ad_free/`, plus changed FEAT-025 tests)
- `ad_free_service_test.dart` — every row of the section 2.3 table with a `FakeBillingGateway`, a temp-dir cache and `fake_async`: the N-s bound, no `unknown` after definitive, refund, pending (closed and open app), mid-session purchase timing, already owned, single flight, resume cadence, retry cap.
- `ad_free_record_test.dart` — parse and encode, invalid inputs, future time, exact key set.
- `play_billing_gateway_test.dart` — mapping table of section 4 against the plugin's fake `BillingClient` (`BillingClientManager` accepts a test factory [Fact](billing_client_manager.dart, `billingClientFactory`)); ack retry; timeout; dispose after `billingUnavailable`.
- `remove_ads_screen_test.dart` — every state, no ad widget with a synthetic photo loaded, Back with no message, semantics announcements, Arabic 200% 360x640.
- `ad_free_isolation_test.dart` — plugin import only in the gateway; tokens only in the gateway; no `consume`, `obfuscated`, `Timer.periodic`, `google_mobile_ads`, `url_launcher`, `print`; only `ads/domain/ad_free.dart` from `ads`; no core feature imports `ad_free`. Self-tests plant each violation.
- `entry_point_test.dart` — exactly one `RemoveAdsScreen.open(` outside the folder, in `privacy_screen.dart`; `adFree*` keys only in the allowed files.
- Changed: `test/ads/ads_isolation_test.dart` (rule for `ad_free`), `test/ads/placement_test.dart` (`photoScreenDirs`), the `entitlementFor` test (release returns the store entitlement), the `AdsSection` widget test (row shown for `notAdFree` and `unknown`, hidden for `adFree`, callback called).

## 9. Risks
| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| R1 The newest compatible `in_app_purchase_android` pulls a Billing Library version Google Play no longer accepts for new apps or updates at release (the cached 0.4.0+10 pulls 7.1.1 [Fact](pub cache); Play's minimum is unverified [Hypothesis]) | Low (V1: 0.5.5 pulls 9.1.0; Play requires 8+ since 2026-08-31) | High (upload rejected) | Spike V1 first; G0 switches to ADR-009 option C (own Kotlin bridge, our pin) behind the same `BillingGateway` |
| R2 False revoke: Play answers OK with no purchases while signed out, after an account switch or with a stale Play cache | Medium [Hypothesis] | High (a paying user sees ads; trust) | Spike V4; if it happens, PRD OQ-9 option "revoke only after two OK-absent answers on separate cold starts" (PRD change) |
| R3 Plugin reconnect loop or hang on phones without Play or with a broken Play service ([Fact] the manager reconnects on every disconnect) | Occurred (V7) | Medium (battery, stuck spinner) | Lazy gateway, 10 s timeouts, dispose after `billingUnavailable`, retry cap; `isReady` before every call and non-retrying calls (section 4); CI no-Play test |
| R4 Test purchases blocked: Play Billing needs the app on a test track, signed with the upload key, with licence testers [Hypothesis]; the release signing key is not set up [Fact](build.gradle.kts, release uses the debug signing config) | High | High (schedule: S5 and the purchase test record cannot run) | Product Owner sets up signing, the product and testers before V4; all non-visual code proceeds with the fake |
| R5 Leak window: paying user, no cache, Play slower than N s → ads may start | Low [Hypothesis] | Medium (C16 limit) | Documented in C16 wording (OQ-6); slot removed ≤ 1 s on answer |
| R6 Refund seen late: Play's purchase cache may lag a refund by hours or days [Hypothesis] | Medium | Low (one user ad-free longer) | Accepted by the PRD; V6 records the lag |
| R7 Acknowledge never succeeds (user offline for days) → Play auto-refunds [Hypothesis: 3 days] | Low | Medium | Ack at every query, cold start included; next OK query revokes cleanly |
| R8 Debug default switches to the store entitlement and changes existing emulator runs | Low | Low | No-Play emulator answers `unavailable` quickly → `notAdFree`, same as before; override still available (OQ-T3) |
| R9 AI-only translations make payment, pending or error lines misleading | Medium | Medium | Short plain copy (≤ 20 words), back-translation review, `AI-reviewed only` |
| R10 `waitUntilFirstFrameRasterized` or injectable's named module parameter behaves differently than assumed | Low | Low | V11, V14; fallbacks: a post-frame callback from `ExactSizeApp`; a plain get_it registration |

## 10. Decisions
- **Relies on:** ADR-001 (stack, Riverpod plus get_it and injectable), ADR-008 (FEAT-025's ads stack and gates, read-only here).
- **Proposes:** ADR-009 (billing library: `in_app_purchase_android` wrapper layer, option C as fallback). Approved 2026-12-05.
- No second ADR: the cache format, the folder and the DI wiring are cheap to change.

## 11. Deliberately left out
- Server-side receipt validation, real-time developer notifications, the Voided Purchases API (no backend; PRD non-goals).
- On-device signature verification with the Play licence key (NFR-4; no real protection without a server).
- The `in_app_purchase` facade and StoreKit (ADR-009; iOS is not planned).
- An activity allow-list in `CheckMergedManifest` (non-exported billing activities are covered by the existing exported-activity rule).
- SharedPreferences, encryption of the cache, a second tier, consumables, promo codes, analytics.
- A "Remove ads" link in the ad slot (PRD OQ-3).

## 12. Open questions, change requests and effort

### 12.1 Open questions for this plan (defaults apply unless the Product Owner says otherwise)
- **OQ-T1 Plugin layer.** Default: `in_app_purchase_android` wrappers directly (ADR-009 option B). Alternative: the facade (option A) or own bridge (option C).
- **OQ-T2 Product ID location.** Default: a `const` in the gateway, set when the Play product exists; a release checklist row blocks the placeholder. Alternative: a dart-define like the ad IDs (more build plumbing, no secrecy gain).
- **OQ-T3 Debug builds without the override.** Default: use the real store entitlement (so purchases can be tried on a test-track install). Alternative: keep `AlwaysNotAdFree` in debug.
- **OQ-T4 Retry back-off after a failure.** Default: 60, 120, 240 s, at most 3 per process, then triggers only.
- **OQ-T5 Cache read started in `main()`.** Default: yes, one line, cache only, no billing call (needed for "≤ 1 s from process start"). FEAT-025 FR-29 ("nothing in `main()` touches ads") is read as not covering FEAT-026's cache.
- **OQ-T6 Start of the N-s clock.** Default: `start()` in `main()`, just after DI set-up, not the true process start; V11 measures the gap.
- **OQ-T7 Row wiring.** Default: `onRemoveAds` callback from `privacy_screen.dart` so the ads folder stays free of `ad_free` imports. Alternative: let `ads_section.dart` import the screen (widens FEAT-025 FR-24 isolation).
- **OQ-T8 OK answer with only a PENDING purchase and no cache.** Default: report `notAdFree` unverified and do not write the cache (FR-6, FR-13).

### 12.2 PRD change requests
None needed now. Conditional: if V4 shows false revokes while signed out (R2), a PRD change to OQ-9 ("two OK-absent answers") is proposed then.

### 12.3 Effort (re-estimate, [Assumption], person-days)
| Area | Days |
|---|---|
| Stage 7 spike V1 to V14 and G0 review (excludes the Product Owner's Play Console and signing set-up) | 1.5 |
| `BillingGateway`, `PlayBillingGateway`, fake, mapping tests | 1.0 |
| `AdFreeRecord`, `AdFreeCache`, `AdFreeService` state machine and tests | 1.5 |
| DI, `AdsModule`, `main.dart`, `AdsSection` row, `privacy_screen` callback, their tests | 0.5 |
| FEAT-016 gates B1 to B5, isolation, placement and entry-point tests | 0.75 |
| Impeccable design pass (lean) | 0.5 |
| `RemoveAdsController`, `RemoveAdsScreen`, widget tests (states, RTL, 200%, semantics) | 1.25 |
| Strings, copy test, translations (5 languages × about 13 keys via `/l10n-translate`) | 0.75 |
| `claims.md` B6 and B7, privacy policy section 5, checklist | 0.5 |
| Real-phone purchase test record (buy, cancel, pending, refund, restore, offline, no Play) and S5 capture | 1.0 |
| CI round trips and buffer | 0.5 |
| **Total** | **about 9.75 d ≈ 2.0 pw** (range 1.7–2.3) |

This is about 0.5 pw above the roadmap's 1.5 pw; the Product Owner updates the roadmap. Cut candidates (Product Owner agreement): run the no-Play row on the CI emulator image only (-0.25 d); drop the E12 timer retries and retry at triggers only, which FR-9e allows (-0.1 d). No cut in the spike, the state-machine tests or the gates.

## 13. Stage 7 verification spike (first task; G0 review before other tasks except non-visual groundwork with the fake)
| Row | Verify | Output |
|---|---|---|
| V1 | Newest `in_app_purchase_android` compatible with Flutter 3.50.1, Dart 3.14, current AGP, minSdk ≤ 28; the Billing Library version it pulls; Google Play's current minimum Billing Library version for new apps and updates; whether the wrappers used in section 4 still exist | Exact pin, or the G0 switch to ADR-009 option C |
| V2 | Merged release manifest diff: permissions (expect BILLING only), activities, services, receivers, providers, `queries`, meta-data; `aapt2 dump permissions`; no INTERNET added by billing | B1 to B3 entries |
| V3 | Dart runtime closure and Gradle module closure; FEAT-016 scan hits in `GeneratedPluginRegistrant.java` | B4, B5 |
| V4 | `queryPurchases` on a real phone with a licence tester: online owned; airplane mode with Play's cache; Play signed out; account switched; Play Store data cleared. Is the answer OK-with-list, OK-empty or an error? | R2 outcome, OQ-9 decision input; FR-3 offline behaviour |
| V5 | Pending: slow test payment method [Hypothesis: available to licence testers]; delivery through the update stream while open; pickup by query after the app was closed; decline and expiry | FR-13 confirmation |
| V6 | Refund and revoke of a test order in Play Console: time until the query stops listing it, with and without opening the Play Store | R6 lag record |
| V7 | No Play (CI API 28 image) and disabled Play Store on a phone: start-connection code, time to answer, reconnect attempts in 60 s, no crash, `unavailable` ≤ 10 s | R3 outcome; NFR-10 |
| V8 | Test set-up: internal test track, upload-key signing, licence testers, whether a locally installed debug build with the same application ID can buy [Hypothesis] | Purchase test procedure for FR-28 |
| V9 | `launchBillingFlow` results: sheet shown, cancel, Back, already owned; the sheet is Play's own UI (C17 manual check) | FR-14, FR-15, C17 |
| V10 | Acknowledge failure offline right after paying, then later success; process killed mid-purchase | FR-8, NFR-3 |
| V11 | Start-up: plugin registration cost, time to first frame before and after (Realme 2 Pro), no billing connection before the first frame, gap between process start and `start()` | NFR-1, OQ-T6 |
| V12 | `getApplicationSupportDirectory()` path lies in a domain excluded by `data_extraction_rules.xml` | FR-5 |
| V13 | `formattedPrice` in `ar` and `hi` locales inside an isolate; TalkBack reading of price and currency | NFR-6, NFR-7 |
| V14 | injectable generates a module method with a `@Named` parameter as section 2.1 assumes | DI wiring, R10 |

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft (Proposed). Covers FR-1 to FR-30 and NFR-1 to NFR-12; proposes ADR-009 |
| 1.0 | 2026-12-05 | Approved by the Product Owner; ADR-009 references updated to Approved. Plan open questions OQ-T1 to OQ-T8 keep their defaults |
| 1.1 | 2026-12-05 | Clarification after the T01 spike and G0 (option B kept): pin 0.5.5; section 4 gateway rule for clients that are not ready and non-retrying calls (V7); section 7.3 B2 to B5 as found, B3 needed for the Billing Library's data-transport logger, B5 not needed; network note names that logger; R1 and R3 updated. Status Under Discussion until re-approved |
