---
id: FEAT-025-TECH
title: Ads with consent flow — Technical Plan
status: Approved
version: 1.1
updated: 2026-12-05
links: [FEAT-025, ADR-008, ADR-001, ADR-006, ADR-007, FEAT-016, FEAT-016-TECH, FEAT-001, FEAT-019, FEAT-026, FEAT-027]
---

# FEAT-025 — Technical Plan

## 1. Summary
One new folder, `lib/features/ads/`, holds all ad and consent code. It sits on one SDK seam (`AdsPlatform`), backed by the `google_mobile_ads` plugin with Google UMP (ADR-008).

A Riverpod `AdsController` runs only after the pick screen's first frame, and in this order:
1. it waits for the FEAT-026 entitlement to leave `unknown`;
2. it refreshes the UMP status once per cold start, maps it to the PRD's five `ConsentState` values (a TCF purpose-1 refusal counts as `refused`), and may open the form over an idle pick screen;
3. only then does it initialise the SDK.

One pure function, `mayRequestAd`, is the Flow A gate.

An `AdSlot(AdPlacement.pick, active: …)` in `PickView` loads one non-personalised banner per visit. It shows the banner only after load, in a bottom area that no control depends on, and releases it when the route stops being current, when a pick starts or when the app goes to the background.

The rest of the work is the deliberate widening of the FEAT-016 gates (manifest, scan, lists, copy tests, claims register), each through the FEAT-016 change procedure. It is checked by isolation tests, a release-ID build check and a hostname-plus-byte-count network capture on the emulator.

Nothing outside the ads folder imports the SDK. The core flow awaits nothing from it.

## 2. Architecture impact

### 2.1 New and changed files
**New module `lib/features/ads/`.** It is the only place exempt from the FEAT-016 scan (FR-24).
- `domain/` is pure Dart with no SDK import:
  - `ad_free.dart`: `AdFreeState`, `AdFreeEntitlement` and `AlwaysNotAdFree`.
  - `consent_state.dart`
  - `ad_placement.dart`
  - `ad_gate.dart`: `mayRequestAd`.
- `data/`:
  - `ads_platform.dart`: the interface.
  - `gma_ads_platform.dart`: the only file that imports `google_mobile_ads`, together with `ad_request.dart`.
  - `ad_request.dart`: `buildAdRequest()` and `audiencePolicy()`.
  - `ad_units.dart`
  - `tcf_reader.dart`
  - `ads_outcome_log.dart`
  - `prompt_counter.dart`: only if CR-2 is accepted.
  - `ads_module.dart`: get_it registrations.
- `presentation/`:
  - `ads_controller.dart`: orchestration, plus `consentStateProvider` for FEAT-027 (FR-36).
  - `ad_slot.dart`
  - `ads_section.dart`: the explainer's Ads part, the Ad choices row and the policy link.

**Changed outside the folder (each listed in the isolation test as an allowed importer):**
- `lib/features/pick/presentation/pick_view.dart`: layout change (section 2.3) and one `AdSlot`.
- `lib/features/privacy/presentation/privacy_screen.dart`: appends `AdsSection()` after part (f).
- `lib/di/injection.dart` / `injection.config.dart`: regenerated registrations.

**Android:**
- `AndroidManifest.xml`: the ad network app-ID `meta-data` with value `${adsAppId}`, plus any start-up overrides decided in spike row V3.
- `android/app/build.gradle.kts`: one `// FEAT-025 ads` block with per-build-type `manifestPlaceholders` and the release-ID check (section 7.3). `CheckMergedManifest` gets the widened allow-lists (FEAT-016 F1–F3).

**Lists and copy:**
- `pubspec.yaml`: `google_mobile_ads` and `url_launcher`, exact pins (FR-33, versions from spike V1).
- `tool/privacy/reviewed_packages.txt` and `android/app/reviewed_dependencies.txt`: new entries with notes.
- `lib/l10n/app_*.arb`: section 8.4.

**Tests:**
- New: `test/ads/*` (section 8.1).
- Changed: `test/privacy/whole_tree_scan_test.dart`, `test/privacy/privacy_copy_test.dart` and the explainer widget test (FEAT-016 F4, F6, F7).

**Docs:** `docs/features/FEAT-016-on-device-privacy/claims.md` (F10, F11).

**Tool:** `tool/ads/capture.sh` (section 8.2).

### 2.2 Runtime flow
```mermaid
flowchart TD
  M[main: no ad code] --> PS[PickScreen first frame]
  PS --> AC[AdsController.start after first frame]
  AC --> E{AdFreeEntitlement}
  E -- unknown --> W[wait on change stream; nothing else]
  E -- adFree --> OFF[stop: no UMP call, no SDK init]
  E -- notAdFree --> U[UMP requestConsentInfoUpdate once per cold start, 10 s timeout]
  U --> MAP[map status + TCF purpose 1 -> ConsentState]
  MAP -- required --> F{pick active and settled 1 s, prompt limit not reached}
  F -- yes --> FORM[UMP form over pick] --> MAP
  MAP -- obtained or notRequired --> INIT[MobileAds.initialize + audiencePolicy, once, guarded]
  INIT --> READY[sdkReady]
  READY --> SLOT[AdSlot visit: mayRequestAd -> load banner -> show on loaded]
```

Import direction: `pick` and `privacy` may import `features/ads/presentation` and `features/ads/domain`. The ads folder imports nothing from any other feature (FR-22, section 8 validation rule).

### 2.3 Slot layout that never moves controls (resolves FR-16 vs AC-2.1)
**The tension.** Today `PickView` centres the cabin with two `Spacer`s inside a viewport-high `IntrinsicHeight` column [Fact](pick_view.dart lines 73-110). Adding a banner anywhere in that column, or under the scroll view, shrinks both spacers and moves the cabin up by half the banner height. Reserving a fixed band breaks FR-16 and FR-17 (zero height on failure).

**Proposal L-B (recommended).** Controls are anchored from the top, and the only flexible space sits below the last control:
- The column order becomes: title, fixed gap, cabin, fixed gap, plaque, privacy entry, `Spacer`, `AdSlot`.
- The gaps are computed from the viewport height only (for example a share of `box.maxHeight`, chosen in the impeccable pass), never from content. Control positions therefore do not depend on whether the slot has height.
- When the banner loads, the slot (16 dp gap plus the banner height) takes space from the trailing `Spacer` only. Nothing above it moves (AC-2.1).
- On failure or a collapse the slot is zero height, and the `Spacer` takes the space back (FR-17). Again nothing above moves.
- Where there is not enough slack (360x640 at 200% font), the column grows past the viewport and the slot sits below the last control, reachable by scroll. The scroll offset stays 0, so again nothing moves. This matches the PRD edge case "content scrolls above the slot".
- The slot sits inside `SafeArea`, so it clears the system gesture area (FR-16).
- The anchored adaptive banner height is known before load [Hypothesis, V11]. It is used only to size the view once loaded, never to reserve space.
- **Cost:** the cabin is no longer exactly centred. This is a visual change to FEAT-001's approved G3 design, so it needs the impeccable pass and the Product Owner.

**Alternative L-A.** Keep the centred look by always centring within (viewport minus a fixed floor band) for ad-eligible visits. The band stays empty until load.
- Good: keeps the G3 composition.
- Bad: it reserves space before load, which contradicts FR-16's wording ("takes space only after an ad has loaded"), so it needs PRD clarification CR-9.

**Alternative L-C.** Append the slot below a viewport-high area. It is literal to FR-16, but the banner is always below the fold. Low viewability [Hypothesis] makes the feature nearly pointless, so it is not recommended.

**Keyboard (AC-2.3).** The pick screen has no text field. `AdSlot` still returns zero size while `MediaQuery.viewInsetsOf(context).bottom > 0`, so the rule holds if a placement is ever added.

**UI gate.** The slot, the pick-screen layout change, the Ads section and the Ad choices row are real UI. Before they are built, tell the Product Owner, then do one lean impeccable pass on Material 3 with one emulator screenshot per key state [Fact](CLAUDE.md, Implementation, Budget). This plan does not design them. Non-visual tasks (gates, controller, platform seam, strings, tests, claims) may start first.

## 3. Components
| Component | Layer | Responsibility | New / changed |
|---|---|---|---|
| `AdFreeState`, `AdFreeEntitlement`, `AlwaysNotAdFree` | domain | FR-26 read-only contract: `AdFreeState get current; Stream<AdFreeState> get changes;`. The default always returns `notAdFree`. FEAT-026 registers its implementation in get_it and replaces the default. | New |
| `ConsentState` | domain | `unknown, notRequired, required, obtained, refused`; no timestamp or ID (FR-36) | New |
| `AdPlacement` | domain | `enum AdPlacement { pick }`, the reviewed list (FR-14) | New |
| `mayRequestAd` | domain | Pure Flow A gate (section 4). It has a table-driven unit test. | New |
| `AdsPlatform` | data | The only SDK seam:<br>- `refreshConsent()`<br>- `consentStatus()`<br>- `purpose1Refused()`<br>- `showConsentFormIfRequired()`<br>- `privacyOptionsRequired()`<br>- `showPrivacyOptions()`<br>- `initialize()`<br>- `loadBanner(width)`<br>Every method returns an enum or value and never throws, and every call has a timeout. Tests use a fake. | New |
| `GmaAdsPlatform` | data | `AdsPlatform` on `google_mobile_ads` and UMP. It catches every exception and maps it to an outcome enum. | New |
| `buildAdRequest()`, `audiencePolicy()` | data | FR-11, FR-12, FR-21, FR-22. No parameters; built from constants only. | New |
| `AdUnits` | data | App and banner unit IDs per build mode, plus the validity rule (FR-37) | New |
| `TcfReader` | data | Reads `IABTCF_gdprApplies` and `IABTCF_PurposeConsents` from the app's default SharedPreferences, through the existing `jni` package [Hypothesis, V4]. It reads nothing else. | New |
| `AdsOutcomeLog` | data | Enum-only lines `exactsize.ads outcome=<CODE>` through the existing `LogSink` pattern (FR-30) | New |
| `PromptCounter` | data | One integer, 0 to 3, in an app-private file for the OQ-4 re-ask limit. Only if CR-2 is accepted. | New (conditional) |
| `AdsController` | state | Orchestration (section 2.2). Exposes `AdsStatus {AdFreeState entitlement; ConsentState consent; bool sdkReady; bool dismissedThisSession}`. Keeps the per-placement last-request time in memory only (FR-18). | New |
| `consentStateProvider` | state | Read-only `ConsentState` for FEAT-027 (FR-36) | New |
| `AdSlot` | UI | One banner per visit. It shows only after load and releases on inactive, not-current or background. Semantics label "Advertisement". | New |
| `AdsSection` | UI | Ads title and body, the Ad choices row (options form, or static text when ad-free or when no choice is offered), the policy link and the neutral message | New |
| `PickView` | UI | Layout L-B and `AdSlot(placement: AdPlacement.pick, active: phase == idle)` | Changed |
| `PrivacyScreen` | UI | Appends `AdsSection()` at the end (FR-7) | Changed |
| `CheckMergedManifest` | build | Widened permission allow-list, provider, receiver, service and `queries` allow-lists, new mutations | Changed |
| Release-ID check | build | Fails a release with a sample or missing ID, and a debug build with a non-sample ID | New |
| `capture.sh` | tool | Network capture: hostnames plus per-UID bytes (section 8.2) | New |

## 4. API contracts
The feature adds no ExactSize server API. These are the internal contracts.

```
// domain (pure Dart)
enum AdFreeState { unknown, notAdFree, adFree }
abstract interface class AdFreeEntitlement {
  AdFreeState get current;          // never throws; FEAT-026's cache, offline too
  Stream<AdFreeState> get changes;  // never errors; FEAT-025 maps an error to unknown (FR-28)
}
enum ConsentState { unknown, notRequired, required, obtained, refused }
enum AdPlacement { pick }

bool mayRequestAd({
  required AdFreeState entitlement,     // must be notAdFree
  required ConsentState consent,        // obtained or notRequired
  required bool sdkReady,               // initialize() succeeded this process
  required bool placementActive,        // AdSlot active and route current and app resumed
  required bool cooledDown,             // >= 30 s since the last request for the placement (FR-18)
  required bool idsValid,               // AdUnits rule (FR-37)
});
// No "online" input: an offline load fails fast and the slot stays collapsed (FR-17).
// No connectivity API is used anywhere (FEAT-016 FR-15).

// data
AdRequest buildAdRequest();             // no parameters: non-personalised flag only (FR-22)
RequestConfiguration audiencePolicy();  // rating cap G [Assumption, OQ-6]; child and under-age tags unspecified (FR-11, FR-12)

Log line (FR-30): exactsize.ads outcome=ENTITLEMENT_UNKNOWN|AD_FREE|CONSENT_REQUIRED|CONSENT_NOT_REQUIRED|
                  CONSENT_OBTAINED|CONSENT_REFUSED|CONSENT_UPDATE_FAILED|FORM_SHOWN|FORM_DISMISSED|FORM_FAILED|
                  SDK_READY|SDK_FAILED|LOAD_OK|LOAD_FAILED|LOAD_TIMEOUT|IDS_INVALID|OPTIONS_FAILED
                  No exception text, URL, error code string or identifier.
Errors: none surface. Every AdsPlatform method catches, times out (10 s [Assumption]) and returns an enum.
```

## 5. Data model

### 5.1 Stored data
- **ExactSize stores no consent record, age, identifier or ad history** (FR-5, FR-11, FR-36).
- The last-request time per placement and the "dismissed this session" flag live in memory only.
- **Conditional (CR-2):** `ads_prompt_count`, a single integer 0–3 in the app support directory. It has no timestamp and no identifier.
- **The SDK and UMP store their own state** in app-private SharedPreferences and databases [Hypothesis]. The FEAT-016 backup rules already exclude the `sharedpref`, `database`, `file` and `root` domains from cloud backup and device transfer [Fact](build.gradle.kts, backup check), so a reinstall asks again (FR-5).
- No migration.

### 5.2 `ConsentState` mapping from UMP (FR-1, FR-4, FR-36)
UMP reports only `unknown | required | notRequired | obtained` [Hypothesis, V4]. "Obtained" means the user answered, including "Do not consent". After a refusal Google may still serve limited ads [Hypothesis]. FR-4 forbids that, so:

| UMP status | TCF signal (read by `TcfReader`) | `ConsentState` | Ads allowed |
|---|---|---|---|
| `unknown`, or update failed with nothing cached | — | `unknown` | No |
| `notRequired` | — | `notRequired` | Yes (non-personalised) |
| `required` | — | `required` | No |
| `obtained` | `IABTCF_gdprApplies != 1` | `obtained` | Yes |
| `obtained` | gdprApplies = 1 and purpose 1 (store/access) consent = `1` | `obtained` | Yes |
| `obtained` | gdprApplies = 1 and purpose 1 not `1`, or the key is missing or unreadable | `refused` | No (fail closed) |

- A form closed with Back while UMP still reports `required` stays `required`. `dismissedThisSession = true` blocks re-showing this session (FR-4).
- Under OQ-1 default A, personalisation purposes do not matter, because every request is non-personalised (FR-11).
- **Fallbacks if V4 fails:** (a) read the TCF keys in a small Kotlin method, which needs a scan exemption for one file (ADR-008, Option B part); or (b) CR-1, which accepts limited ads after a refusal. The Product Owner chooses.

### 5.3 Entitlement states (FR-26, FR-27, FR-28)
| State | Consent call | SDK init | Slot | Ad choices row |
|---|---|---|---|---|
| `unknown` (or an interface error) | No | No | Collapsed | Neutral message on tap [Assumption: no other string exists] |
| `adFree` | No | No | Not built | Static "Ads are removed on this phone." |
| `notAdFree` | Once per cold start | After consent allows | Per gate | Opens the options form |

- **If FEAT-026 never leaves `unknown`:** FEAT-025 keeps failing closed (no consent, no ads) for the whole session. It does not time out to `notAdFree`, because that would show ads and run the SDK for a paying user whose cache is slow, which breaks US-5 and C16.
- The missing piece is a FEAT-026 rule: resolve within a bounded time, and decide what "no cache" means on first start. It is raised as CR-5 for the FEAT-026 PRD.
- Until FEAT-026 is integrated, `AlwaysNotAdFree` applies.
- After a mid-session switch to `adFree`, an SDK that was already started stays loaded in memory until the process ends [Hypothesis: no un-initialise API]. It makes no further requests. NFR-12 holds fully from the next cold start, and this is recorded in the test record.

## 6. Integrations
- **`google_mobile_ads` with Google Mobile Ads SDK and UMP** (ADR-008). Versions are pinned after V1.
  - **What leaves the device, through the SDK:** see the PRD section 10 table. It is filled from the vendor disclosure for the pinned version [PLACEHOLDER] in `claims.md` (F10).
  - **What ExactSize gives the SDK:**
    - the app ID from build config;
    - the banner unit ID;
    - the non-personalised request flag;
    - the `RequestConfiguration` (rating cap, unspecified child and under-age tags);
    - the banner width.
  - The width is a layout value and is listed in the FR-22 allow-list as "banner size". Nothing else is passed.
  - **UMP traffic** (consent info update, form) happens only when the entitlement is `notAdFree`. Ad traffic happens only after consent allows.
- **`url_launcher`** opens the policy URL [PLACEHOLDER, https] in the system browser on tap (FR-10). It is imported only in `ads_section.dart`.
  - The browser handles offline itself. ExactSize cannot know the connection state without a connectivity API (FEAT-016 FR-15), so the neutral message shows only when `launchUrl` returns false (CR-3).
- **`jni`** (already pinned) is used for `TcfReader` (V4).
- **FEAT-026** provides `AdFreeEntitlement` (FR-26).
- **FEAT-027** may read `consentStateProvider` (FR-36).

## 7. Security & privacy

### 7.1 Money, PCI-DSS and Bangladesh Bank
No change to PRD section 10:
- No money, cards or tokens are handled, so there is no PCI-DSS scope.
- Bangladesh Bank rules are N/A for the app.
- The publisher account and payout details are never in the app or the repo.
- All IDs and URLs here are `[PLACEHOLDER]`.

### 7.2 Isolation
Enforced by tests, section 8.1:
- **One folder.** `google_mobile_ads` may be imported only by `data/gma_ads_platform.dart` and `data/ad_request.dart`, `url_launcher` only by `presentation/ads_section.dart`, and `jni` only by `data/tcf_reader.dart`.
- **Import allow-list for the ads folder** (deny by default):
  - `dart:async`, and `dart:io` (only in `prompt_counter.dart`);
  - `package:flutter/…`, `material_ui`, `flutter_riverpod`, `get_it`, `injectable`, `path_provider` (counter only);
  - the three SDK-type packages above;
  - its own files, `l10n/app_localizations.dart` and `ui/booth.dart`.
  - Any import of `features/(pick|crop|compression|export|target|presets|privacy|metadata)` or other app code fails with the PRD section 8 message.
- **Who may import the ads folder:** only `pick_view.dart`, `privacy_screen.dart`, `di/*`, FEAT-026's future entitlement file (domain only) and FEAT-027 (domain and `consentStateProvider` only).
- **No user data reaches the request builder:**
  - `buildAdRequest()` and `audiencePolicy()` take no parameters.
  - A test inspects the built `AdRequest`: keywords, content URL, neighbouring URLs and the custom targeting map are all empty, and the non-personalised flag is set. `extras` holds at most the non-personalised key (CR-8).
  - A source test asserts that `AdRequest(` and `RequestConfiguration(` appear only in `ad_request.dart`.
  - `AdSlot` receives only an `AdPlacement` and a `bool`.
- **No region inputs:** the ads folder must not reference `Locale`, `localeName`, `TelephonyManager`, location or IP lookups (FR-6). The source test bans these tokens in `ads/domain` and `ads/data`.

### 7.3 Ad IDs (FR-37)
**App ID:**
- `manifestPlaceholders["adsAppId"]` per build type. Debug and profile use the vendor's published sample app ID [Hypothesis, V6].
- Release reads the Gradle property `exactsize.adsAppId`. It is never committed. Local builds take it from a git-ignored `android/local.properties`; CI takes it from a repository secret or variable (OQ-T2).
- The release-variant check (in `CheckMergedManifest`, one more rule) fails when the merged `com.google.android.gms.ads.APPLICATION_ID` value is missing, `[PLACEHOLDER]`, or starts with the sample publisher prefix.
- The debug variant check fails when the value is not the sample.

**Banner unit:**
- `AdUnits.banner = kReleaseMode ? String.fromEnvironment('EXACTSIZE_ADS_BANNER') : <sample banner ID>`.
- The release value is passed with `--dart-define-from-file` from a git-ignored file.
- Build check: the same Gradle rule decodes Flutter's `dart-defines` Gradle property and fails a release whose banner ID is empty or a sample [Hypothesis: Flutter passes dart-defines to Gradle as a base64 list, V6].
- **Fail closed at run time as well:** `AdUnits.valid()` is false for a release with a sample or empty ID, or a debug build with a non-sample ID. The gate (`idsValid`) then blocks every request and logs `IDS_INVALID`. A unit test covers all four combinations.
- **Testing:** debug, CI and QA builds also register test devices through UMP and ads debug settings, only when `!kReleaseMode` and only from a dart-define [PLACEHOLDER]. Nobody taps live ads.

### 7.4 Logging and the SDK's own start-up
**Logging (FR-30):**
- `AdsOutcomeLog` writes enum codes only. The scan of the ads folder bans `print` and `debugPrint` outside it, the same rule FEAT-016 applies to the privacy folder.
- Release builds set no SDK debug or test flags.
- SDK logcat output is the vendor's. C5 already says "ExactSize's logs".

**SDK start-up providers (FR-25):**
- Any provider or initializer that the merged manifest shows (V2, V3) is either:
  - switched off with the vendor's documented manifest flag [Hypothesis], or
  - removed with `tools:node="remove"` under a recorded exception to FEAT-016 FR-8 (F3).
- The gate's provider allow-list then pins the result.

### 7.5 New privacy risks found (flagged)
1. **Limited ads after a refusal.** Google's limited-ads path could send requests after "Do not consent" [Hypothesis]. Covered by section 5.2 and CR-1.
2. **Process-start code for ad-free users.** SDK providers run at process start even for ad-free users [Hypothesis]. Covered by V3 and F2/F3, and checked by the ad-free capture.
3. **Privacy Sandbox permissions.** `ACCESS_ADSERVICES_TOPICS` and `ACCESS_ADSERVICES_ATTRIBUTION` may be declared by the SDK [Hypothesis]. They are interest and measurement APIs, at odds with "not personalised" (C14). The default proposal is to remove them under the F3 exception (OQ-T3).
4. **WebView banner.** The WebView-based banner may read the clipboard or use JavaScript bridges inside the SDK. This cannot be proven from ExactSize code. It stays disclosure only, and the ad never shares a screen with user pixels (FR-15).
5. **Consent form over the photo flow.** A share-in while the consent form is open leaves the vendor form over the photo flow, because the app cannot close it [Hypothesis, V7]. CR-7.
6. **Traffic through Google Play services.** Some SDK traffic may run in the Google Play services process (a different UID), so the per-UID capture does not see it [Hypothesis]. Stated as a capture limit in the test record.

## 8. Requirement coverage

| Requirement | How it is met |
|---|---|
| FR-1 | UMP through `AdsPlatform` is the only CMP (ADR-008). `mayRequestAd` admits only `obtained` or `notRequired`. A certified CMP is confirmed in V1 from the vendor's list [Hypothesis]. Test: gate table. |
| FR-2 | `AdsController` calls `refreshConsent()` at most once per process, after the first frame, with a 10 s timeout. On failure it uses the cached status, and with nothing cached the state is `unknown`. No connectivity check: offline simply fails. Test: fake platform counts calls across rebuilds; offline row in the capture. |
| FR-3 | The form opens only when `AdSlot(active: true)` on the pick route has been current, idle and resumed for 1 s [Assumption, settle time]. This covers a cold share-in, whose result is drained after start and sets the phase to opening [Fact](pick_controller.dart lines 84-92, 197). OQ-4 (a) is the default. Tests: widget test with a fake platform (form not requested when inactive, pushed or opening); `pick_share_test` row with EEA debug geography (V7). The warm share-in race is CR-7. |
| FR-4 | Back or dismiss → `dismissedThisSession`, no reopen this session. A load failure is silent. The re-ask limit of 3 needs CR-2. Test: controller unit test. |
| FR-5 | No ExactSize consent storage (section 5.1). Reinstall asks again (backup rules exist). Test: the isolation test bans `dart:io` and preferences writes in the ads folder except `prompt_counter.dart`. |
| FR-6 | Region comes only from UMP. Token ban on locale, location and telephony in `ads/data` and `ads/domain`. The manifest gate still bans location and phone-state permissions. |
| FR-7 | `AdsSection` appended to `PrivacyScreen`, with a 48 dp row. Taps: pick → explainer entry → (scroll) → Ad choices = 2 taps. When UMP reports privacy options not required, the row shows a short static text (CR-4). Widget test: tap count, 48 dp, scrollable at 200%. |
| FR-8 | After `showPrivacyOptions()` returns, the controller re-reads the status. If ads are no longer allowed, `AdSlot` drops the view at once. The pick banner was already released when the explainer was pushed, so removal is well under 1 s. Test: fake platform, `pump(Duration(seconds: 1))`, no `AdWidget`. |
| FR-9 | `showPrivacyOptions()` failure → one `SnackBar` with `adsChoicesUnavailable`. The text names no network (passes the FEAT-016 FR-15 word test). |
| FR-10 | `url_launcher` `launchUrl(external)` on tap only. The URL constant is https, and a release check refuses `[PLACEHOLDER]` (unit test on the constant plus a release-checklist row). Offline handling: CR-3. |
| FR-11 | `buildAdRequest()` sets non-personalised. `audiencePolicy()` leaves the child-directed and under-age tags unspecified. There is no age UI. Test: the built objects' fields. |
| FR-12 | One function, `audiencePolicy()`, in `ad_request.dart`. OQ-1 options B or C change it and the store declarations. |
| FR-13 | Release checklist rows in `claims.md` (F10): target audience (no under-13 group), "contains ads", the advertising ID declaration matched to the merged manifest, OQ-1 = A (2026-12-04). |
| FR-14 | `enum AdPlacement { pick }`. `test/ads/placement_test.dart`: the values equal the fixed set `{pick}`, and a source scan of `lib/` finds `AdSlot(` only in `pick_view.dart`, which maps to `AdPlacement.pick`. Adding a value fails the test with the PRD section 8 message. |
| FR-15 | `test/ads/no_ad_on_photo_screens_test.dart` pumps crop, result (running, failure, check, export), target, the explainer and an error booth, each with a synthetic photo loaded, and finds no `AdSlot` (onstage). It also pushes a route over pick and asserts no `AdWidget` even with `skipOffstage: false`, because the pick route stays mounted under the flow. FEAT-026 screens are added when they exist. |
| FR-16 | Layout L-B (section 2.3). `AdSlot` has zero size until `onAdLoaded`, then a 16 dp gap plus the banner. Zero size while the keyboard is open. Widget test: record `tester.getRect` of every button and the plaque before and after a fake load at 360x640 and 411x891, 1.0 and 2.0 text scale; they are equal (AC-2.1). |
| FR-17 | Load failure, timeout (10 s), offline, gate closed or `adFree` → `SizedBox.shrink()`. No placeholder, spinner or text. Widget test per cause. |
| FR-18 | One load per visit (a visit starts when the route becomes current and active). No refresh: banner refresh is switched off in the vendor console [Hypothesis, V5] and no reload code exists. 30 s per placement, in memory. Test: fake clock. |
| FR-19 | Only `BannerAd` with an anchored adaptive size. The isolation test bans `InterstitialAd`, `AppOpenAd`, `RewardedAd`, `RewardedInterstitialAd` and `NativeAd` tokens. |
| FR-20 | `AdSlot` disposes the `BannerAd` when `active` turns false (the pick phase leaves idle on tap, set synchronously before the system UI launches [Fact](pick_controller.dart line 99)), when `ModalRoute.isCurrentOf(context)` turns false (same frame as a push), and on `AppLifecycleState.inactive/hidden/paused`. A late `onAdLoaded` after release disposes the ad and attaches nothing. Tests: widget tests with a fake banner that records `dispose()`. V11 checks that the platform view is torn down before the next route paints. NFR-2 covers memory. |
| FR-21 | `audiencePolicy()` sets the max content rating (G [Assumption]). Blocked categories are set in the vendor console (release checklist row). |
| FR-22 | Section 7.2: no-parameter builder, field-inspection test, the `AdRequest(` location test and the import allow-list, with the PRD section 8 messages. |
| FR-23 | `CheckMergedManifest` (F1, F2): reviewed allow-list gains INTERNET, ACCESS_NETWORK_STATE and AD_ID, plus any other V2 finding that the Product Owner accepts, each with a note.<br>Banned set gains location, phone state, `QUERY_ALL_PACKAGES` and contacts, alongside the existing camera, media and storage bans.<br>New `queries`, provider, receiver and service allow-lists.<br>Mutations: ACCESS_FINE_LOCATION, READ_PHONE_STATE, QUERY_ALL_PACKAGES, unknown provider, unknown `queries` intent, unknown permission. |
| FR-24 | The scan's `exempt` map gains the folder key `lib/features/ads/` (prefix match, F4), with the reason and a FEAT-016 PRD change-log line. The scan stays deny-by-default elsewhere. If `GeneratedPluginRegistrant.java` hits a token (V13), that one file is exempted too, with a reason. Only one Gradle block. |
| FR-25 | `main()` gets no ad code. `initialize()` runs only after the gate's consent and entitlement checks. Auto-start components: V3 plus F2/F3. Capture rows S1, S5 and S6 (section 8.2) show zero ad hosts, and zero app-UID bytes in S5 and S6. |
| FR-26 | `AdFreeEntitlement` and `AlwaysNotAdFree`, registered by default in `ads_module.dart`. FEAT-026 overrides it. Test: the controller with a stream that errors → `unknown`. |
| FR-27 | Section 5.3 table. Tests per state: fake platform call counts are zero for `unknown` and `adFree`; the row text for `adFree`. |
| FR-28 | The controller listens to `changes`. `adFree` → status update → `AdSlot` drops the view and disposes. Test: emit `adFree` while loaded, `pump(1 s)`, no `AdWidget`, no further `loadBanner`. Refund → `notAdFree` → normal rules at the next visit. |
| FR-29 | Start only from a post-frame callback of the first pick frame. Every platform call is wrapped in try, timeout and an enum. Nothing in `main()` or the core flow awaits the ads code. Tests: a fake platform that throws or never completes; the pick screen stays interactive and `app_start_test` is unchanged. |
| FR-30 | `AdsOutcomeLog`, the enum list in section 4. A test asserts that each code line matches `^exactsize\.ads outcome=[A-Z_]+$`. No debug flags in release (a source test checks that `setTestDeviceIds` / debug settings sit only under `!kReleaseMode`). |
| FR-31 | `claims.md` update (F10): C6 and C7 false for the ads build, C1 and C5 qualified, C12–C16 added with check types, inventory ads column from the vendor disclosure. Through the FEAT-016 FR-12 procedure. |
| FR-32 | Keys `privacyAdsTitle` and `privacyAds`, with `@description` "Register: C12, C14, C15". Literal vendor name. Own cap 50 English words, at most 20 words per sentence (OQ-14, F6). Proposed English is in section 8.4. |
| FR-33 | Exact pins in `pubspec.yaml`. Dart closure entries and Gradle coordinates with network, data and permission notes, bootstrapped from the test and task output (V13). |
| FR-34 | `claims.md` release checklist rows (F10): Data safety from the pinned disclosure, ads and advertising-ID declarations, policy URL [PLACEHOLDER], capture S1–S7 on the release candidate, six-language form record, OQ-15 result or waiver. |
| FR-35 | New keys (section 8.4) through `/l10n-translate` into es, pt, hi, id and ar, `AI-reviewed only`. `privacy_copy_test` extends the banned-phrase, 20-word, placeholder and presence checks to `ads*` keys (F6). |
| FR-36 | No analytics code (isolation test bans analytics packages, and the scan already does). `consentStateProvider` is exposed read-only. |
| FR-37 | Section 7.3: manifest placeholder check, dart-define check and the run-time `idsValid` gate, with unit tests. |
| NFR-1 | SDK start after the first frame. Measure `app_start_test` / `flutter run --profile --trace-startup` time-to-first-frame and pick-interactive time, ads build (notAdFree, consent obtained) against `adFree`, 5 runs each on the 2 GB emulator. Budget 300 ms. Record the APK size difference (`--analyze-size`). |
| NFR-2 | Rerun `memory_profile_test`, `memory_preflight_test`, `decode_matrix` and the FEAT-004 compression matrix on the 2 GB profile, after a banner was loaded and released on the pick screen (a debug hook in the test harness only, with sample IDs) on the local emulator with Play services. CI's emulator likely lacks Play services, so this run is local and recorded [Hypothesis, V9]. Android vitals after launch go in the release checklist. |
| NFR-3 | FR-2, FR-17 and FR-29. `offline_test.dart` runs unchanged with the ads build (default entitlement `notAdFree`). Rows added to the FEAT-016 offline matrix (F11). |
| NFR-4 | `AdSlot` is a `Semantics(container: true, label: adsSlotLabel)`. TalkBack check on the emulator (V11). If the WebView exposes its own focus nodes, fallback `ExcludeSemantics` with a Product Owner note (CR-10). The row is 48 dp. 200% and RTL widget test for `AdsSection`. Vendor form TalkBack is recorded. |
| NFR-5 | Section 8.4, `/l10n-translate` per language. The vendor form language per locale is recorded (AC-9.3, OQ-11). |
| NFR-6 | FR-22 tests, FR-30 log tests, capture (hostnames and bytes only; no payload decryption, see 8.2). |
| NFR-7 | Exact pins, reviewed lists, one folder. The scan still bans other ad, analytics and crash imports outside the folder, and the isolation test bans them inside it. ExactSize code creates no `WebView`: the token ban stays except in the exempt folder, where the isolation test bans `WebView` too. |
| NFR-8 | Every ads string `@description` names a C-ID or "vendor disclosure row". `claims.md` maps the Data safety rows. |
| NFR-9 | minSdk 28 unchanged. The plugin's minSdk is at most 28 (V1). Without Play services: `initialize` and the UMP update fail or time out, giving `unknown` and silence. The CI API 28 emulator (likely without Play services [Hypothesis, V9]) runs the whole bundle with the ads build, which gives free no-GMS coverage. |
| NFR-10 | Sample IDs only outside release. Synthetic fixtures. `[PLACEHOLDER]` in docs. |
| NFR-11 | Swapping touches only the ads folder (`gma_ads_platform.dart`, `ad_request.dart`), the Gradle block, the lists, the register and `privacyAds`. |
| NFR-12 | `adFree` → no UMP or init calls (unit test). Capture S5: zero app-UID bytes on a cold start, given V3. Mid-session limit noted in section 5.3. |

### 8.1 Tests (new, `test/ads/`)
- `ad_gate_test.dart`: the `mayRequestAd` truth table, plus the `ConsentState` mapping table of section 5.2, with a fake `TcfReader`.
- `ads_controller_test.dart`: order of calls; once per cold start; entitlement states; dismissal; withdrawal; refund; a platform that throws or hangs; log lines.
- `ad_slot_test.dart`: no movement (rects), collapse causes, release on inactive, push and background, late load dropped, semantics label, keyboard.
- `ads_section_test.dart`: per entitlement, options failure message, policy link, 48 dp, 200% Arabic RTL.
- `placement_test.dart`: FR-14.
- `no_ad_on_photo_screens_test.dart`: FR-15.
- `ads_isolation_test.dart`: import allow-list and importers; SDK-type package locations; banned tokens (other formats, `Locale`, location, telephony, `WebView`, `print`); `AdRequest(` location; request field inspection; debug settings only under `!kReleaseMode`.
- `ad_units_test.dart`: the four ID combinations.

### 8.2 Network capture on the emulator (FR-25, AC-8.4, NFR-6)
**Goal:** prove "zero ad-network requests" per state without decrypting traffic, and without rebooting the running emulator (CLAUDE.md, Budget).

**Two signals per run:**
1. **Hostnames.** `adb shell settings put global http_proxy 10.0.2.2:8080`, with a host-side proxy in pass-through mode that logs only the CONNECT or SNI host names. There is no TLS interception, no CA install and no payload capture. Reset afterwards with `settings put global http_proxy :0` [Hypothesis: the SDK's HTTP stack honours the global proxy, V8]. The host names are classed in the test record as "CMP" or "ad" from the spike's observations.
2. **Bytes per app UID.** `adb shell dumpsys netstats detail` (or `/proc/net/xt_qtaguid` where present), filtered by the app UID, before and after each run [Hypothesis, V8]. This catches traffic that ignores the proxy (QUIC or UDP).

**Limits (stated in every record):**
- Traffic that the SDK delegates to the Google Play services process is under another UID [Hypothesis].
- Payload contents are not inspected. "No user data in requests" rests on the FR-22 static tests and on the fact that the SDK receives nothing else.

**States** (a debug build with sample IDs; `adb shell pm clear` between states; UMP debug geography EEA or "not EEA" from a dart-define, debug only):

| Row | Setup | Expect |
|---|---|---|
| S1 | Fresh, EEA, before answering the form | CMP hosts only; zero ad hosts |
| S2 | EEA, "Do not consent" | No ad hosts for the session and on the next cold start |
| S3 | EEA, consent | Ad hosts only after the answer |
| S4 | Not EEA (not required) | Ad hosts after the first frame |
| S5 | `adFree` (debug-only entitlement override from a dart-define; default implementation untouched) | Zero CMP hosts, zero ad hosts, zero app-UID bytes, cold start and 60 s idle |
| S6 | `unknown` forever (same override) | Same as S5 |
| S7 | Airplane mode, stored consent | Zero bytes; core flow rows pass |

**Release candidate:** the same S1–S7 on the real phone with the release build, registered as a test device in the vendor console. Signal 2 plus the proxy where possible (FR-34). Recorded in `claims.md`.

### 8.3 Memory, start-up, size
See NFR-1 and NFR-2. One record table in the test record: run date, emulator profile, ads state, peak RSS per matrix compared with the last FEAT-002 and FEAT-004 records, time to first frame and APK size difference.

### 8.4 Strings (FR-35, FR-32; English drafts, final wording after the design pass)
| Key | English draft | Register |
|---|---|---|
| `privacyAdsTitle` | Ads | — |
| `privacyAds` | ExactSize shows ads from Google. Ads may use your phone's advertising ID. The ads are not personalised. ExactSize never gives ads your photos. (about 22 words) | C12, C14, plus the vendor disclosure row |
| `adsChoices` | Ad choices | C15 |
| `adsChoicesNotNeeded` | No ad choice is needed where you are. Ads are not personalised. (CR-4) | C14 |
| `adsRemoved` | Ads are removed on this phone. | C16 |
| `adsChoicesUnavailable` | This can't open right now. Try again later. | — |
| `adsPolicyLink` | Privacy policy | — |
| `adsSlotLabel` | Advertisement | — |

- "Google" is the literal vendor name under ADR-008 [Assumption: the Product Owner accepts naming the network].
- The `privacyAds` sentence about the advertising ID follows the pinned disclosure (V2: AD_ID declared or not).
- No key has an ICU placeholder.

## 9. Risks
Ranked by likelihood × impact.

| # | Risk | Likelihood | Impact | Mitigation | Stage 7 verification |
|---|---|---|---|---|---|
| 1 | After "Do not consent", UMP reports `obtained` / `canRequestAds` and Google serves limited ads, so requests happen after a refusal (breaks FR-4 and the consent goal) | High | High | `TcfReader` purpose-1 check, failing closed (section 5.2). Fallbacks: Kotlin read or CR-1. | V4 and capture S2 |
| 2 | SDK components start at process start (init provider, androidx.startup, WorkManager, measurement) and touch the network for `adFree` or `unknown` users (breaks FR-25, NFR-12, AC-5.1, C16) | Medium | High | V3 list, then vendor flags or `tools:node="remove"` under F3. The provider allow-list pins the result. | Capture S5 and S6 (zero app-UID bytes) |
| 3 | The merged manifest grows beyond the PRD's expected set (AD_ID, `ACCESS_ADSERVICES_*`, WAKE_LOCK, RECEIVE_BOOT_COMPLETED, FOREGROUND_SERVICE, `queries`, exported receivers), giving Data safety or claim mismatches or policy questions | High | Medium | Gate failure names each one. Each is reviewed under FEAT-016 FR-12. OQ-T3 for the Privacy Sandbox permissions. The register and inventory are updated in the same change. | V2: print the merged release manifest and `aapt2 dump permissions` |
| 4 | The consent form shows over the photo flow: a warm share-in arrives while the form is open, and the form cannot be closed by the app. Or a cold share-in races the settle timer. | Medium | Medium | 1 s settle on an idle, current pick route. CR-7 records that the vendor form cannot be closed. | V7: `pick_share_test` with EEA debug geography, cold and warm |
| 5 | The WebView banner costs memory and frame time on 2 GB phones. A banner held into crop or compression causes OOM or jank (NFR-1, NFR-2). | Medium | High | Release on inactive, not-current or background (FR-20). Start after the first frame. Matrices rerun. | V11, V12, section 8.3 records |
| 6 | Non-personalised is not what the vendor actually applies (npa ignored under TCF, console default personalised), so C14 is false | Medium | High | Request flag plus the vendor-console "non-personalised only" setting, as a checklist row. Wording follows the vendor's term. | V5 from the pinned vendor docs; request object unit test |
| 7 | Play judges the audience to include children (OQ-1 A), or the combined review requires child-directed handling, and the release is blocked | Low–Medium | High | `audiencePolicy()` is the one switch (FR-12). OQ-15 review before release. | Release checklist (FR-13), not a spike row |
| 8 | Plugin and SDK incompatible with Flutter 3.50.1, AGP or the 16 KB rule. The SDK's native libraries fail the alignment CI step. | Medium | Medium | Pin after V1. The existing 16 KB CI step catches it. Fallback: ADR-008 Option B. | V1, V10 |
| 9 | Capture blind spots (QUIC, Play services UID) give false confidence | Medium | Medium | Two signals. Limits stated in every record. A real-phone release-candidate run. | V8 |
| 10 | Release ships with sample IDs (no revenue) or debug uses real IDs (account policy risk) | Low | High | Gradle check, run-time `idsValid`, checklist row | V6 |
| 11 | FEAT-026 never resolves `unknown` (no ads for a whole session), or someone adds a timeout that shows ads to paid users | Low | Medium | Fail closed in FEAT-025. CR-5 goes into the FEAT-026 PRD. | Controller test; FEAT-026 Stage 6 |
| 12 | TalkBack reads the WebView ad as many nodes or traps focus (AC-2.5) | Medium | Low | `Semantics` container; `ExcludeSemantics` fallback (CR-10) | V11 |
| 13 | Effort overrun: list bootstrap of about 30–60 Gradle modules, gate rework, matrices | Medium | Medium | Spike first. Cut candidates in section 12.4. | — |

## 10. Decisions
- **Proposes ADR-008:** `google_mobile_ads` with Google UMP, one network, no mediation. Main alternative: a native Kotlin bridge (Option B).
- **Relies on ADR-001** (Flutter 3.50.1, Riverpod for state, get_it for services, minSdk 28, module layout), **ADR-006 and ADR-007** (the bridges stay untouched; the SDK must not add or widen a FileProvider, which the gate already enforces), and **FEAT-016-TECH** (gates and procedure).
- **No other ADR.** The entitlement contract (FR-26) is a three-value Dart interface between two unreleased features and is cheap to change, so it lives in this plan. SDK isolation is enforced by tests, not by a structural choice that would be costly to reverse.

## 11. Deliberately left out
- Mediation, a second network and other ad formats (FR-19, OQ-3, OQ-9).
- A custom consent UI, an age gate and personalised ads (OQ-1 = A).
- Any connectivity check. Offline is detected by failure, never asked for.
- A settings screen. Ad choices lives in the explainer (OQ-7 R1).
- In-app analytics or counters (FR-36). The only stored number is the conditional prompt counter (CR-2).
- A bundled offline copy of the privacy policy (OQ-10 default).
- TLS interception in the capture: it would need a network-security config change in the app.
- Un-initialising the SDK mid-session after a purchase. It is not possible [Hypothesis] and not needed: requests stop.
- iOS, ATT and App Store labels.
- Visual design of the slot, the Ads section and the row (impeccable gate, section 2.3).
- Editing `prd.md`, the FEAT-016 docs, the roadmap or FEAT-026 docs. Everything below is proposed only.

## 12. Open questions, change requests and effort

### 12.1 Open questions for this plan
- **OQ-T1 (non-blocking) Layout.** L-B, top-anchored controls with a flexible floor (recommended, no PRD change, but it changes the FEAT-001 G3 look); L-A, centred with a reserved floor band (needs CR-9); or L-C, below the fold. **Default: L-B**, final in the impeccable pass.
- **OQ-T2 (non-blocking) Release IDs in CI.** CI's release build needs an app ID and a banner ID. Options:
  - (a) repository variables holding the real IDs (they are not secret, since they ship in the APK, but stay out of the repo and docs);
  - (b) a CI-only dummy, non-sample ID, which the check accepts only with an explicit `exactsize.adsCi=true` flag.
  **Default: (a).**
- **OQ-T3 (non-blocking) Privacy Sandbox permissions** (`ACCESS_ADSERVICES_TOPICS`, `ACCESS_ADSERVICES_ATTRIBUTION`, `ACCESS_ADSERVICES_AD_ID`, if V2 shows them). Remove Topics and Attribution under the F3 exception and keep the rest declared, or keep everything declared. **Default:** remove Topics and Attribution, which matches non-personalised (C14).
- **OQ-T4 (non-blocking) Debug-only overrides** (UMP debug geography, test device hash, entitlement override for S5 and S6), read from dart-defines and compiled only under `!kReleaseMode`. **Default:** yes, in the ads folder only, guarded by a source test.

### 12.2 PRD change requests (proposed; `prd.md` is not edited)
| ID | PRD item | Gap | Proposal |
|---|---|---|---|
| CR-1 | FR-4, AC-1.2, section 5 flow | UMP has no "refused" state, and Google may serve limited ads after a refusal [Hypothesis] | Keep FR-4 and add "a refusal is read from the CMP's standard consent signal (TCF purpose 1)". Only if V4 fails: the Product Owner chooses between a small Kotlin read and accepting limited ads (which changes FR-4 and C15 wording) |
| CR-2 | FR-5 vs FR-4 / OQ-4 (re-ask limit 3) | Counting dismissals across cold starts needs stored state, but FR-5 says no consent record of our own | Clarify FR-5: "one integer prompt count (0–3), no timestamp or ID, app-private, excluded from backup, is allowed". Alternative: drop the limit and re-ask every cold start while UMP reports `required` |
| CR-3 | FR-10, AC-4.4 | ExactSize cannot know it is offline without a connectivity API (FEAT-016 FR-15); the browser shows its own offline page | "The link opens the system browser; if no browser can open it, the neutral message shows" |
| CR-4 | FR-7, FR-35 | The "short information view" where no choice is offered needs a string that FR-35 does not list | Add the key `adsChoicesNotNeeded` to FR-35 |
| CR-5 | FR-26, FR-27, AC-5.3 (and the FEAT-026 PRD) | Nothing bounds how long `unknown` lasts | No FEAT-025 timeout (it would show ads to paying users). Add to the FEAT-026 PRD: "report `notAdFree` or `adFree` within [N] s of cold start; define the first start with no cache" |
| CR-6 | Section 9 edge case "flips to adFree while the form is open: close the form" | The app probably cannot close the UMP form [Hypothesis, V7] | "Ignore the form's result; make no ad request" |
| CR-7 | FR-3, AC-1.5 | A warm share-in arriving while the form is open leaves the vendor form over the photo flow | Accept: the user answers or presses Back first, and the photo flow continues unchanged. Record it as a known limit |
| CR-8 | FR-22 ("no extras") | The plugin may send the non-personalised flag as an `npa` extra [Hypothesis, V5] | Allow-list "the non-personalised flag in whatever form the SDK requires, and the banner size" |
| CR-9 | FR-16 vs AC-2.1 | Only if L-A is chosen | "The slot shows nothing until load; the pick screen may keep an empty floor band on ad-eligible visits" |
| CR-10 | AC-2.5, NFR-4 | A WebView ad may expose its own accessibility nodes [Hypothesis, V11] | If V11 fails: "the ad is announced once as an advertisement and its content is excluded from TalkBack", with the Product Owner checking store policy |
| CR-11 | AC-5.1, NFR-12 (conditional) | If V3 shows that an SDK component cannot be kept from instantiating at process start | Clarify "no SDK initialisation call and no network traffic" instead of "no SDK start-up". Only if V3 fails |

Also noted for the roadmap (not edited): FEAT-025 at 2.0 pw needs updating (section 12.4). PRD section 11 conflicts (a)–(e) stay as listed there.

### 12.3 FEAT-016 change requests (each through FEAT-016 FR-12, with Product Owner approval and a FEAT-016 PRD change-log line)
| ID | FEAT-016 item | Doc change | Test or gate change |
|---|---|---|---|
| F1 | FR-8 permission allow-list | Allow INTERNET, ACCESS_NETWORK_STATE and AD_ID (plus accepted V2 findings), each with a note, in the ads build | `CheckMergedManifest`: move them from `network` to `reviewed`. Replace the "INTERNET added", "ACCESS_NETWORK_STATE" and "AD_ID added" mutations with location, phone-state and `QUERY_ALL_PACKAGES` mutations. `claims.md` section 3 table. |
| F2 | FR-8 (scope widened to components) | The gate also reviews providers, receivers, services and `queries` | New allow-lists with notes and mutations (unknown provider, unknown `queries` intent, exported receiver) |
| F3 | FR-8 "never strip with `tools:node="remove"`" | A recorded exception for named SDK components or permissions (V3, OQ-T3) only | The gate requires that each removal is on a named list, so an unlisted removal fails |
| F4 | FR-9 scan, AC-6.3 | The exempt list is no longer empty: `lib/features/ads/` (folder) and possibly `GeneratedPluginRegistrant.java` | `whole_tree_scan_test.dart`: prefix match for folder keys; `exemptProblems` checks that the folder exists; self-test that a file under an exempt folder is skipped and a sibling folder is not |
| F5 | FR-10 lists | New Dart and Gradle entries with notes; the "network: none" header comment no longer holds for every entry | `reviewed_packages.txt` and `reviewed_dependencies.txt` entries; the header line is reworded |
| F6 | FR-3 word cap (OQ-14) | The Ads part is a separate section with its own 50-word cap; the 160-word cap stays for parts (a)–(f) | `privacy_copy_test`: exclude `privacyAds` from `isPartBody`, add its own cap test, change the key count 16 → 18, extend the banned-phrase and 20-word checks to `ads*` keys |
| F7 | FR-4 "no external link", explainer widget test | The explainer may hold the Ads section's one link and the Ad choices row | The "no InkWell or link semantics" assertion is limited to parts (a)–(f), and `AdsSection` is exempt |
| F8 | FR-15 connectivity messages (OQ-13) | The neutral Ad choices message is allowed because it names no network | No test change expected (the message has no connectivity words); `adsChoicesUnavailable` is noted in the test comment |
| F9 | FR-6 "no placeholders" | A literal vendor name is not a placeholder | Doc clarification only; the test checks `{` |
| F10 | `claims.md` register, inventory, permission table, release checklist | C1, C5, C6 and C7 per PRD section 10; C12–C16; inventory ads column; permission table; FR-13 and FR-34 rows | `privacy_copy_test` register-ID check covers the new keys |
| F11 | FR-14 offline matrix and FEAT-016 PRD change log | Rows: cold start ads build offline (no form, no slot, no message); Ad choices offline (neutral message). Change-log lines for F1–F10. | Manual matrix only |

### 12.4 Effort (re-estimate, [Assumption], person-days)
| Area | Days |
|---|---|
| Stage 7 spike V1–V14 (versions, merged manifest, auto-start, TCF read, capture method, IDs), with a G0 review with the Product Owner | 2.0 |
| FEAT-016 gate changes F1–F4 (manifest allow-lists, mutations, scan prefix exemption) | 1.25 |
| Reviewed lists bootstrap F5 (about 10–15 Dart and 30–60 Gradle entries with notes [Hypothesis]) | 0.75 |
| Domain, platform seam, `GmaAdsPlatform`, `TcfReader`, request builder, `AdUnits` and ID build check | 2.0 |
| `AdsController` (orchestration, entitlement, mapping, guards, logs, cap) with unit tests | 1.5 |
| Isolation, placement and FR-15 tests | 0.75 |
| Impeccable design pass (slot, pick layout, Ads section, row), lean | 0.5 |
| `AdSlot` and pick layout L-B, release rules, widget tests (rects, a11y) | 1.5 |
| `AdsSection`, Ad choices, policy link, widget tests (RTL, 200%) | 0.75 |
| English strings and copy-test changes F6–F9 | 0.5 |
| Translations, 5 languages × 8 keys via `/l10n-translate` | 0.5 |
| `claims.md` F10–F11, Data safety draft from the disclosure, checklist | 0.5 |
| Network capture script and S1–S7 on the emulator | 1.0 |
| Memory matrices, start-up and size records | 0.75 |
| Core-flow regression (airplane, SDK failure, unreachable form), TalkBack, six form languages | 0.75 |
| CI round trips and buffer | 0.5 |
| **Total** | **about 15.5 d ≈ 3.1 pw** (range 2.7–3.5) |

- This sits within the PRD's draft of 2.5–3.5 pw and is about 1.1 pw above the roadmap's 2.0. The Product Owner updates the roadmap.
- **Cut candidates** (each needs Product Owner agreement): the prompt counter (CR-2 alternative, -0.25 d); the F2 receiver, service and `queries` allow-lists, reviewing them by hand in the checklist instead (-0.5 d); the real-phone capture limited to S1, S2 and S5 (-0.25 d).
- **No cut** in the spike, consent, isolation or capture work: those carry the privacy promise.

## 13. Stage 7 verification spike (first task; G0 review before other tasks except non-visual groundwork)
| Row | Verify | Output |
|---|---|---|
| V1 | `google_mobile_ads` version for Flutter 3.50.1, Dart 3.14, current AGP, minSdk at most 28; the UMP and Mobile Ads SDK versions it pulls; UMP on the vendor's certified-CMP list | Exact pins, record |
| V2 | Merged release manifest: permissions (including AD_ID and `ACCESS_ADSERVICES_*`), providers, receivers, services, activities, `queries`, `<property>`; `aapt2 dump permissions` | Permission and component list for F1–F3 and claims |
| V3 | Components that run at process start, their network use, and the documented switches (flags such as delayed or optimised init [Hypothesis], provider removal) | Overrides and the F3 list; capture S5 passes |
| V4 | UMP statuses, `canRequestAds` after a refusal, where the TCF keys live and their format; read through `jni` from `lib/features/ads/data/` | `TcfReader` feasible, or the fallback decision |
| V5 | Non-personalised mechanism at the pinned version, its interplay with TCF, the console setting, banner auto-refresh off | Request builder and checklist rows; CR-8 needed or not |
| V6 | Published sample app and banner IDs, the shared sample prefix, Flutter's `dart-defines` Gradle property format | ID check design confirmed |
| V7 | UMP debug geography and test devices; Back dismissal status; programmatic close; privacy-options requirement status outside the EEA; form vs share-in, cold and warm | Settle time; CR-6, CR-7 |
| V8 | Global proxy honoured without a reboot; pass-through host logging; per-UID byte counters on API 36 | `capture.sh`; limits text |
| V9 | CI API 28 emulator image without Play services: ads silent, bundle passes | NFR-9 record |
| V10 | 16 KB alignment of SDK native libraries; APK size difference | CI step result |
| V11 | Platform-view mode, teardown before the next route paints, adaptive size known before load, TalkBack on the banner | FR-20 and AC-2.5 confirmation or CR-10 |
| V12 | Cost of `MobileAds.initialize` on the main thread; start-up trace | NFR-1 baseline |
| V13 | Dart runtime closure, Gradle module list, scan hits in `GeneratedPluginRegistrant.java` | F4 and F5 inputs |
| V14 | `url_launcher` on API 28–36: `launchUrl` result with no browser; `queries` entry needed or not | FR-10 and the F2 `queries` list |

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-04 | First draft |
| 1.0 | 2026-12-04 | Approved by the Product Owner; plan open questions OQ-T1 to OQ-T4 keep their defaults; PRD CR-1 to CR-11 and FEAT-016 F1 to F11 still need separate approval |
| 1.1 | 2026-12-05 | Copy table follows PRD 1.2: `adsChoicesUnavailable` and `adsChoicesNotNeeded` wording (T21 review, Product Owner chose to fix the English first). Re-approved by the Product Owner 2026-12-05 |
