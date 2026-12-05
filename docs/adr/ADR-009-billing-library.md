---
id: ADR-009
title: Billing library — Flutter's in_app_purchase_android wrapper layer, used directly, behind one store-neutral gateway
status: Approved
version: 1.0
updated: 2026-12-05
links: [FEAT-026, FEAT-026-TECH, FEAT-025, FEAT-016, ADR-001, ADR-006, ADR-007, ADR-008]
---

# ADR-009 — Billing library for the one-time ad-free purchase

Format: lightweight [MADR](https://adr.github.io/madr/).

## Context
FEAT-026 (Approved 1.0) sells one non-consumable in-app product through Google Play Billing, restores it, caches it, re-checks it for refunds and reports `unknown`, `notAdFree` or `adFree` through FEAT-025's `AdFreeEntitlement` [Fact](docs/features/FEAT-026-ad-free-purchase/prd.md, FR-1 to FR-13; lib/features/ads/domain/ad_free.dart). PRD NFR-11 asks for one billing plugin or bridge, pinned exactly, in the reviewed lists, chosen in this ADR.

What the PRD needs from the library, beyond "buy":
- **Exact Play response codes.** Only `OK` is definitive; `OK` with the product absent revokes; any error leaves the cache alone (FR-6, FR-10, FR-12). An API that turns "no purchases" into "nothing happened" is not enough.
- **Purchase state per purchase** (PURCHASED, PENDING, unspecified) and **acknowledge** without consume (FR-1, FR-8, FR-13).
- **No obfuscated account or profile IDs** (FR-11), **no alternative billing** (FR-20).
- **Bounded behaviour on phones without Play**: no tight reconnect loop, no hang (FR-9, FR-16, FR-21, NFR-10).
- **Store-neutral seam** for a possible iOS later, with no iOS work now (PRD non-goals).

Constraints that make this costly to reverse: the library sets the merged-manifest entries, the reviewed Dart and Gradle lists and the claims (FEAT-016 FR-8, FR-10; C16, C17), and its version must satisfy Google Play's minimum Billing Library version at upload time [Hypothesis: Google deprecates older Billing Library major versions on a yearly schedule; the current minimum is unverified].

Stack: Flutter 3.50.1, Dart 3.14, Riverpod plus get_it and injectable, minSdk 28, `jni` and `jni_flutter` already in the app [Fact](pubspec.yaml; docs/adr/ADR-001-app-stack.md). Precedents: small Kotlin bridges where Dart cannot reach the platform (ADR-006, ADR-007), and a Google-maintained Flutter plugin pinned and gated for ads (ADR-008).

Local evidence (no web research): the local pub cache holds `in_app_purchase` 3.2.3 (depends on `in_app_purchase_android` ^0.4.0, `in_app_purchase_platform_interface` ^1.4.0, `in_app_purchase_storekit` ^0.4.0) and `in_app_purchase_android` 0.4.0+10, which declares `minSdk = 21`, an empty plugin manifest and `implementation("com.android.billingclient:billing:7.1.1")` [Fact](%LOCALAPPDATA%/Pub/Cache/hosted/pub.dev, the packages' pubspec.yaml, android/build.gradle.kts and AndroidManifest.xml). Its `BillingClientManager` reconnects as soon as the service disconnects and transparently retries any call that returns `serviceDisconnected` [Fact](in_app_purchase_android-0.4.0+10/lib/src/billing_client_wrappers/billing_client_manager.dart, lines 116–129 and 189–206). These are cached copies, not necessarily the latest releases. Every other statement about versions, manifest entries or Play behaviour is a [Hypothesis] until the Stage 7 spike (FEAT-026 tech plan, section 13).

## Decision drivers
- Exact response codes and purchase states (FR-6, FR-8, FR-12, FR-13).
- Smallest footprint: fewest packages, permissions and manifest entries; billing code in one folder (FR-24, NFR-11).
- Billing Library version acceptable to Google Play at release.
- No hang, no loop, no crash without Play (FR-16, FR-21, NFR-3, NFR-10).
- Solo developer: least native code, testable with a fake behind one Dart interface (FR-27).
- No backend, no third party besides Google (FR-23, NFR-5, PRD non-goals).

## Options considered

### Option A — `in_app_purchase` (Flutter team's app-facing plugin) through its facade
- **Good:**
  - Maintained by the Flutter team, same family as the plugins already accepted [Hypothesis: published by flutter.dev].
  - Documented, widely used purchase flow; iOS later is the same facade.
  - Pure Dart for the app; no Kotlin of ours.
- **Bad:**
  - The facade's `restorePurchases()` reports owned purchases as stream events; "OK and none owned" and "no answer" look alike [Hypothesis], so FR-10 and FR-12 would need the Android platform addition (`queryPastPurchases`) anyway.
  - Pulls `in_app_purchase_storekit` (iOS) into the Dart closure: one more reviewed entry and dead code on Android.
  - The facade's buy call has consumable options (`autoConsume`) that a source test must keep away from FR-1 [Hypothesis].
  - Same Billing Library version and reconnect behaviour as Option B, because B is what A uses on Android.

### Option B — `in_app_purchase_android` only, used through its BillingClient wrapper layer (recommended)
- **What it is:** depend on the Android implementation package directly and call its wrappers (`BillingClientManager`, `BillingClient.queryPurchases`, `queryProductDetails`, `launchBillingFlow`, `acknowledgePurchase`, `purchasesUpdatedStream`) [Fact for the method names in 0.4.0+10](pub cache, billing_client_wrapper.dart), from one file: `lib/features/ad_free/data/play_billing_gateway.dart`.
- **Good:**
  - Exposes Play's own response codes and purchase states almost one to one, which is what FR-6, FR-8, FR-12 and FR-13 are written against.
  - Fewer Dart packages than A (no facade, no StoreKit) [Hypothesis: closure is `in_app_purchase_android`, `in_app_purchase_platform_interface` plus packages already listed].
  - No Kotlin of ours; the plugin's empty manifest means only the Billing Library's own entries are merged [Fact for 0.4.0+10].
  - Fakeable: our `BillingGateway` interface hides the plugin entirely.
- **Bad:**
  - The wrapper layer is a 0.x API and may change on a minor bump [Hypothesis]; the exact pin and one gateway file contain that.
  - Billing Library version is the plugin's choice (7.1.1 in the cached 0.4.0+10). If Play requires a newer major at release, B is blocked until the plugin catches up.
  - `BillingClientManager` reconnects on every disconnect and retries `serviceDisconnected` calls without a limit [Fact](billing_client_manager.dart). On a phone with a broken Play service this could loop; our gateway must create it lazily, time out every call, and dispose it after a `billingUnavailable` answer.
  - iOS later needs StoreKit work in a second gateway (acceptable: the PRD plans no iOS).

### Option C — Own Kotlin bridge over the Play Billing Library in `MainActivity` (ADR-006 and ADR-007 pattern, one `MethodChannel`)
- **Good:**
  - We choose and pin the Billing Library version ourselves, so Play's minimum can always be met.
  - Full control of connection, reconnect and timeouts; no Flutter plugin registrant entry; no new Dart packages.
  - Follows a bridge pattern the project already tests. `com.android.billingclient` is not on the FEAT-016 native ban list, so no scan exemption is expected [Fact](test/privacy/whole_tree_scan_test.dart, `_nativeRules`).
- **Bad:**
  - About 250–400 lines of Kotlin plus a channel contract and its tests [Assumption]; billing code then lives in two places (Kotlin and `lib/features/ad_free/`), against FR-24's "one new folder" unless the plan records the Kotlin file as part of it.
  - Activity lifecycle for `launchBillingFlow`, listener plumbing and process death are ours to get right.
  - Same permission and manifest entries as A and B (they come from the Billing Library, not the wrapper), so no privacy gain.

### Option D — JNIgen bindings to the Billing Library, called from Dart (ADR-001's preferred interop)
- **Good:** no Kotlin source; we pin the Billing Library version; consistent with ADR-001.
- **Bad:**
  - Billing is callback-heavy (`BillingClientStateListener`, `PurchasesUpdatedListener`, response listeners); each needs a Dart-implemented Java interface and thread hops [Hypothesis: supported by `jni` 1.2.1 but untested here].
  - `launchBillingFlow` needs the current Activity, which ADR-006 already judged awkward from JNIgen alone (ADR-006, option C).
  - Highest uncertainty for the money path; not studied further unless C is rejected.

### Option E — Third-party purchase platforms or community plugins
- Subscription platforms with their own backend validate receipts on their servers: purchase data leaves the phone to a third party, against FR-23, NFR-5 and the "no backend" non-goal. Rejected.
- Community plugins wrapping the Billing Library: no maintainer advantage over A and B, and another reviewer burden. Listed so the choice is explicit; not studied.

## Decision
Recommend **Option B**: `in_app_purchase_android`, pinned to an exact version chosen in spike V1, used only through its BillingClient wrapper layer and only inside `lib/features/ad_free/data/play_billing_gateway.dart`, behind the store-neutral `BillingGateway` interface. It gives the exact codes the PRD is written against with the fewest packages and no native code. The gateway closes B's gaps: lazy creation after the first frame, a 10 s timeout and `try/catch` on every call (mapped to "no answer"), single-flight queries, and disposal of the connection after `billingUnavailable` so the plugin's reconnect cannot loop.

**Main alternative:** Option C, chosen at the spike's G0 review if (1) the newest compatible `in_app_purchase_android` pulls a Billing Library major that Google Play no longer accepts for new apps or updates at the planned release date, or (2) the no-Play and broken-Play rows (V7) show a reconnect loop or hang the gateway cannot bound. The `BillingGateway` interface makes the switch a one-file swap plus a Kotlin file; the manifest, lists and claims change little because the Billing Library is the same.

Final once the Product Owner approves.

## Consequences
- **Easier:** one gateway file to fake in tests; no Kotlin; iOS later adds a second gateway behind the same interface.
- **Harder:**
  - The release depends on the plugin's Billing Library version meeting Google Play's minimum; each plugin bump is re-checked by the FEAT-016 gates (manifest, lists).
  - A 0.x wrapper API may break on update; the exact pin and the gateway's unit tests catch it.
  - FEAT-016's gates gain one permission, a billing `queries` entry and new reviewed entries (FEAT-026 tech plan, section 7.3).
- **Stage 7 must verify** (FEAT-026 tech plan, section 13): the newest `in_app_purchase_android` compatible with Flutter 3.50.1 and Dart 3.14 and the Billing Library version it pulls; Play's current minimum Billing Library version; the merged manifest and Gradle closure; behaviour offline, signed out, pending, refunded, already owned and without Play; reconnect count without Play.
- **Follow-up:** Play Console in-app product `[PLACEHOLDER: product ID]`, price points (PRD OQ-2), an internal test track signed with the upload key and licence-tester accounts `[PLACEHOLDER]` (Product Owner, external).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft (FEAT-026 Stage 6) |
| 1.0 | 2026-12-05 | Approved by the Product Owner |
