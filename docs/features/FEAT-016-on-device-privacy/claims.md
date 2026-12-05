---
id: FEAT-016-CLAIMS
title: ExactSize privacy claims register, data inventory and release checklist
status: Proposed
version: 0.8
updated: 2026-12-05
links: [FEAT-016, FEAT-016-TECH, FEAT-016-TASKS, FEAT-018, FEAT-007, FEAT-011, FEAT-013, FEAT-014, FEAT-025, FEAT-027]
---

# Privacy claims register and release checklist (FEAT-016)

This is the living copy of FEAT-016 PRD section 10 (PRD OQ-8 default). Every user-facing privacy sentence and every store statement maps to a claim ID here (NFR-7). Change it only through the change procedure in section 4. The build gates point here: `checkMergedManifest`, `checkReviewedDependencies` and `test/privacy/*`.

## 1. Claims register

Check types:
- **code test:** fails `flutter test` or the release build.
- **manifest check:** `checkMergedManifest`.
- **manual checklist:** section 6, run per release candidate.
- **disclosure only:** true by nature; nothing to test.

| ID | Plain claim | Check | Ad-free build | Build with ads (FEAT-025) | With preset updates (FEAT-013) | Check type | Explainer / app keys |
|---|---|---|---|---|---|---|---|
| C1 | ExactSize never uploads your photos or signatures | FR-9 scan; FR-8 manifest; FR-19 for later code | True | True for ExactSize code; the SDK is not provable (flag 3) | True if the fetch carries no user data | code test + manifest check | pickPrivacyNote, privacyOnPhone |
| C2 | Every core step works without internet | FR-14 matrix; FR-16 | True | True; ads do not load | True; bundled presets remain | manual checklist (FR-14) + code test (FR-16) | privacyOffline |
| C3 | No account or sign-in | FR-10 dependency list; no sign-in code | True | True | True | code test (FR-10 lists; no sign-in code) | privacyOnPhone |
| C4 | Temporary copies are deleted when you finish, or at the next start | Start-up sweeps in `lib/main.dart` [Fact](lib/main.dart); temp-file tests | True | True | True | code test (temp-file and sweep tests) | privacyKept |
| C5 | Logs hold only short status codes | Enum-only wrappers; per-feature privacy tests; FR-18 | True for ExactSize code | SDK logs excluded; say "ExactSize's logs" | True | code test (enum-only wrappers, FR-18 test) | privacyKept |
| C6 | ExactSize has no permission to use the internet (internal and store-form use only, not in the explainer) | FR-8 | True | False | False | manifest check (FR-8) | (internal and store form only) |
| C7 | ExactSize collects no data (store label only after OQ-7) | Data inventory below | Reading to confirm | False; use SDK disclosure | Reading to confirm | manual checklist (inventory, OQ-7) | (store label only, after OQ-7) |
| C8 | Saved and shared copies leave ExactSize's control | Disclosure only | True | True | True | disclosure only | privacyCopies, exportPrivacy |
| C9 | Gallery, keyboard and receiving apps follow their own rules | Disclosure only | True | True | True | disclosure only | privacyOutside |
| C10 | ExactSize reads only the photo you choose | Manifest bans CAMERA, READ_EXTERNAL_STORAGE, READ_MEDIA_* [Fact](android/app/build.gradle.kts); FEAT-007 FR-8 on API 28 | True | True | True | manifest check + code (FEAT-007 FR-8) | privacyReads |
| C11 | The file ExactSize saves does not carry your original photo's location, camera model or time taken | FEAT-018 FR-1 to FR-6: `test/features/metadata/output_allow_list_test.dart` (allow-lists, encoder outputs, DPI), `integration_test/metadata_matrix.dart` (real decode path, canaries, orientation, HEIC), share-in row in `integration_test/pick_share_test.dart`; FR-12 command on a release-build export (section 6) | True | True for the saved file; never generalise to location | True | code test | privacyFileDetails |
| C12 | ExactSize never gives ads your photos, file names or what you do in the app | FEAT-025 FR-22, FR-24: `test/ads/ads_isolation_test.dart` (ads folder imports no photo, crop, compression or export code; no image, URI, path or measured value reaches the SDK); FR-15 `test/ads/placement_test.dart`; release-candidate capture (section 6; T23 was cut, so this is the only device evidence) | n/a | True | True | code test + manual checklist (capture pending) | privacyAdsTitle, privacyAds |
| C13 | No ad is shown while your photo or signature is on screen | FEAT-025 FR-14, FR-15, FR-20: `test/ads/placement_test.dart` (an ad slot only on the pick screen), `test/ads/ad_slot_test.dart` (released when a route is pushed, when inactive and in the background) | n/a | True | True | code test | (none; layout rule) |
| C14 | The ads are not personalised (Google's term: non-personalised ads) | FEAT-025 FR-11, FR-22, CR-8: `test/ads/ad_units_test.dart` (every request is `AdRequest(nonPersonalizedAds: true)`, sent as `npa=1`; rating cap G); vendor console set to non-personalised only (section 6); Topics and Attribution permissions removed (section 3) | n/a | True under OQ-1 option A | True | code test + manual checklist (vendor console) | privacyAdsTitle, privacyAds, adsChoicesNotNeeded |
| C15 | You can change or withdraw your ad choice at any time | FEAT-025 FR-7, FR-8: `test/ads/ads_section_test.dart` (the Ad choices row opens the vendor's options form; a failure shows the neutral message), `test/ads/ad_slot_test.dart` (withdrawal removes the banner within 1 s); vendor form per region (section 6) | n/a | True | True | code test + manual checklist | adsChoices |
| C16 | Once your purchase is confirmed on this phone, ads and the ad software stay off (FEAT-026 OQ-6 wording) | FEAT-025 FR-25, FR-27, CR-11: `test/ads/ad_gate_test.dart`, `test/ads/ads_controller_test.dart` (`adFree` and `unknown` make zero platform calls); FEAT-026: `test/ad_free/ad_free_service_test.dart` (cache gives `adFree` before any billing call; a purchase emits `adFree` before the cache write; an error never revokes), `test/ad_free/play_billing_gateway_test.dart` (only Play's OK answers count; a client that is not connected is no answer); device capture S5 after a test purchase (section 6, FEAT-026-T17). Limit: on a first start with no cache, ads may start if Google Play has not answered within 10 s, and stop within 1 s of the answer (FEAT-026 FR-3) | n/a | True once FEAT-026 ships, with the limit | True once FEAT-026 ships, with the limit | code test + manual checklist (S5 pending) | adsRemoved, adFreeBenefit, adFreeDone |
| C17 | Google Play handles the payment; ExactSize never sees payment details | FEAT-026 FR-20, FR-23: `test/ad_free/ad_free_isolation_test.dart` (no token, order ID, receipt or signature outside the gateway file; no WebView, text field or public key in the ad-free folder), `test/ad_free/play_billing_gateway_test.dart` (no account or profile ID sent); manual: the purchase sheet is Google Play's own UI (FEAT-026-T09 V9) | n/a | True once FEAT-026 ships | True once FEAT-026 ships | code test + manual checklist (V9 pending) | adFreePayNote |

Every `privacy*` explainer key and every ads key that makes a claim names its claim IDs in its `@description` in `lib/l10n/app_en.arb`. `test/privacy/privacy_copy_test.dart` checks this, and checks that each cited ID has a row above.

**Wording rule (FEAT-010 FR-12):** no in-app, store or doc text may say the DPI label makes a portal accept the file, or that DPI makes a picture sharper or bigger. The DPI is a label only; no claim ID is cited for it.

## 2. Data inventory (Google Play Data safety input)

The columns cover the ad-free build and the build with ads (FEAT-025, `google_mobile_ads` 9.2.0 with `play-services-ads` 25.5.0 and UMP 4.0.0). The ads column is a draft: each SDK row is [Hypothesis] until it is checked against the vendor's Data safety disclosure for the pinned versions ([PLACEHOLDER]: disclosure page and date checked), before the Data safety form is filled (section 6).

| Data type (Play category) | Touched | Leaves the device through ExactSize | Build with ads: through the ad SDK (draft) | Note |
|---|---|---|---|---|
| Photos and videos | Yes, the chosen photo or signature | No | No (C12) | In memory plus app cache; Save and Share are user actions. How Play treats a user-initiated share through the system chooser is unconfirmed (OQ-7) |
| Files and docs | Yes, via the document picker | No | No (C12) | Same |
| Location | No | No | Approximate location from the IP address [Hypothesis, per vendor disclosure]; no precise location (no location permission) | EXIF GPS is not read; the re-encode carries no source metadata [Fact](docs/features/FEAT-007-export-share/prd.md, section 9, FEAT-004 FR-2). No "location removed" claim until FEAT-018 is verified. Verified by FEAT-018 C11 for the saved file; still no "location removed" wording |
| Personal info, financial info | No | No | No | Purchases are handled by Google Play (FEAT-026) |
| Purchase status (FEAT-026) | Yes: a yes/no ad-free flag, the time of the last check with Google Play and a format version, in app-private storage (`ad_free.json`), excluded from backup and device transfer | No: ExactSize has no server; the flag never leaves the phone through ExactSize | n/a (not given to the ad SDK) | The purchase itself (account, payment, order) is handled by Google Play under Google's terms; ExactSize stores no token, order ID, account, price or device ID (FEAT-026 FR-5, FR-23) |
| Billing diagnostics (FEAT-026) | Not by ExactSize's code | No | The Google Play Billing Library's own diagnostic logger (Google data transport) may send billing-library usage and error events to Google over the INTERNET permission [Hypothesis: content per Google's disclosure, no app data] | Declared in the reviewed lists (FEAT-016 3.0 B3, B4); to be confirmed against Google's Data safety guidance for Play Billing before the form is filled |
| App activity, app info and performance | No SDK; nothing sent by the app | No | Ad interactions (views, taps) and diagnostics such as crash and performance data [Hypothesis, per vendor disclosure]; collected and shared with the ad network | Platform crash data: OQ-7 |
| Device or other IDs | None | No | Advertising ID (AD_ID permission declared) and app set ID [Hypothesis, per vendor disclosure]; collected and shared with the ad network for non-personalised ads, frequency capping and fraud prevention | With ads: advertising ID [PLACEHOLDER per SDK] |
| Permissions declared | `WRITE_EXTERNAL_STORAGE`, API 28 only | n/a | See section 3 | Disclosure text is FEAT-007's input [Fact](docs/roadmap.md, FEAT-007 row) |
| Account, deletion request | No accounts | n/a | n/a | Nothing off-device to delete |

## 3. Permissions (release APK)

This table mirrors the reviewed allow-list in `android/app/build.gradle.kts` (`checkMergedManifest`). It was checked with `aapt2 dump permissions` on the release APK (arm64, ads build, real app ID from the git-ignored local file) on 2026-12-05 (FEAT-025-T22); it equals the FEAT-025-T07 result except that the receiver permission now carries the application ID `com.trinomiallabs.exactsize`. Re-checked on 2026-12-05 for FEAT-026-T06 (release APK with the billing plugin, three ABIs): the same set plus `com.android.vending.BILLING`.

| Permission | Why | Since |
|---|---|---|
| `android.permission.WRITE_EXTERNAL_STORAGE` (`maxSdkVersion` 28) | Save to the gallery on Android 9 only (FEAT-007 FR-8) | FEAT-007 |
| `com.trinomiallabs.exactsize.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Declared by `androidx.core` for the app's own non-exported receivers; no user-visible effect | FEAT-007 (renamed with the application ID, 2026-12-05) |
| `android.permission.INTERNET` | Ad SDK and consent platform only; ExactSize's own code makes no network call (FEAT-016 FR-9 scan, ads folder exempt) | FEAT-025 (F1) |
| `android.permission.ACCESS_NETWORK_STATE` | Ad SDK | FEAT-025 (F1) |
| `com.google.android.gms.permission.AD_ID` | Ad SDK reads the advertising ID; must match the Play Console advertising ID declaration (section 6) | FEAT-025 (F1) |
| `android.permission.ACCESS_ADSERVICES_AD_ID` | Ad SDK, Privacy Sandbox advertising ID | FEAT-025 (F1) |
| `android.permission.WAKE_LOCK` | Ad SDK (Play services background work) | FEAT-025 (F1) |
| `android.permission.FOREGROUND_SERVICE` | Ad SDK (Play services background work) | FEAT-025 (F1) |
| `com.android.vending.BILLING` | Google Play Billing for the one-time ad-free purchase; IPC to the Play Store app (FEAT-016 3.0 B1) | FEAT-026 (B1) |

Removed by name (F3): `ACCESS_ADSERVICES_TOPICS` and `ACCESS_ADSERVICES_ATTRIBUTION`, because interest and measurement APIs do not fit non-personalised ads (C14). The ad-free build of R1 never shipped; every release build carries the ads permissions above.

**Backup:** `allowBackup="false"`, and `dataExtractionRules` excludes all app data from cloud backup and device transfer (FR-17).

**Reviewed dependency lists:**
- `android/app/reviewed_dependencies.txt`: Gradle modules, checked by the release build.
- `tool/privacy/reviewed_packages.txt`: Dart packages, checked by `flutter test`.

## 4. Change procedure (FR-12)

A change that adds any of the following must complete the steps below in the same change:
- the INTERNET permission;
- a third-party SDK;
- an app-initiated network call;
- new data collection;
- a new way a photo leaves the phone.

Steps:
- [ ] Update the claims register (section 1) and the data inventory (section 2). Update the permission table (section 3) if a permission changes.
- [ ] Update the explainer parts and their translations through `/l10n-translate` (status `AI-reviewed only`), or block the release until they are done.
- [ ] Change the FEAT-016 PRD through its change log, with the Product Owner's approval.
- [ ] Record the decision in `docs/product/decisions.md`.
- [ ] Only then widen a gate. A gate is widened by:
  - an entry on the permission allow-list;
  - a reviewed-list entry with its note;
  - an exempt path in the source scan. The exempt list is empty in R1, and each entry also goes into the PRD change log.

Source (PRD FR-12): Change procedure: a change that adds INTERNET, a third-party SDK, an app-initiated network call, new data collection or a new way a photo leaves the phone shall, in the same change: update the claims register and data inventory; update the explainer parts and their translations (or block the release); change this PRD through its change log with Product Owner approval; and record the decision. Gate failure messages shall point here.

## 5. Offline matrix (FR-14)

Run once per release candidate, on a real phone, with a release build.

Offline means **airplane mode on, Wi-Fi off and mobile data off**. Check it first with `adb shell ping -c 1 -W 2 1.1.1.1`, which must answer "Network is unreachable". On the Realme 2 Pro, Wi-Fi stays connected in airplane mode (FEAT-016-T10 Test record), so airplane mode alone is not offline there.

| Row | Expected | Date | Device / build | Result |
|---|---|---|---|---|
| Cold start | Pick screen, no network wait | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Pick: system photo picker, local photo | Target screen | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Picker opened offline and returned (CANCELLED). Not selected: the newest picker item was not the synthetic photo, so nothing of the owner's was opened; the same accept path is covered by the files and share-in rows |
| Pick: camera | Target screen | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Camera app opened offline, cancelled with Back, no capture (a capture would show the room); returns to the pick screen |
| Pick: Choose from files | Target screen | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass (synthetic file chosen by its name only) |
| Pick: share-in | Target screen | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Target entry | Values accepted | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Pick a preset | Open the form list, search, pick a spec, Continue: works with no delay and no network message (FEAT-011) | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed), synthetic Test Form A/B library (local, uncommitted) | Pass: list opened at once, search filtered, pick filled the fields with the keyboard closed, crop and compression reached "Matches your target" |
| Pick a preset: source note (FEAT-014) | After the pick, the source block (source, website as plain text, last-checked date, check-notice prompt) shows under the row with no network wait, no link and no network message; see source note | 2026-11-28 | Realme 2 Pro, API 36, release (debug-signed) demo build, synthetic Test Form A/B/C library, fixed demo date | Pass: offline checked (ping "Network is unreachable"); list and card source lines opened at once; after picking Test Form A photo the label, source, website, last-checked line and prompt showed; Continue tapped; logcat for the app held no form id, title, host or date; after force-stop and reopen the row read "Choose a form" with no block |
| Crop | Continue works | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Compress | Result reached | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Check | Verdict shown | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass (Matches your target) |
| Save | Saved message | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Share | System chooser opens (what the receiving app does is its own business) | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass (chooser opened, cancelled, no screenshot) |
| Explainer | Opens at once, no spinner, no error | 2026-11-27 | Realme 2 Pro, API 36, release (debug-signed) | Pass |
| Cold start, build with ads (FEAT-025 F11) | Pick screen; no consent form, no ad slot, no message, no wait | | release candidate | Pending (run per release candidate) |
| Ad choices, build with ads (FEAT-025 F11) | Tap the row: the neutral message "This can't open right now. Try again later."; nothing else breaks | | release candidate | Pending (run per release candidate) |
| Cold start offline with an ad-free cache (FEAT-026 B7) | Pick screen at once; no consent form, no ad SDK call, no ad slot, no message, no wait | | release candidate after a test purchase | Pending (FEAT-026-T17) |
| Remove ads: Buy and Restore offline (FEAT-026 B7) | The screen shows "Buying is not available right now. Try again later." within 10 s; Restore shows the same line; nothing else breaks; going back online and reopening shows the price | | release candidate | Pending (FEAT-026-T17) |

## 6. Release checklist (FR-13)

Before each store submission:

- [ ] `aapt2 dump permissions` on the release APK matches section 3.
- [ ] Both gate markers exist after the release build (`build/app/outputs/privacy/*.ok`). CI asserts them.
- [ ] The offline matrix (section 5) passes on a real phone.
- [ ] The register (section 1) agrees with the explainer, the store listing text in six languages and the Data safety answers. Nothing in the listing claims more than the register.
- [ ] The privacy policy is live at `https://www.trinomiallabs.com/exact-size-privacy-policy` (set in the app, FEAT-025 FR-10, on 2026-12-05 before the page existed), describes the ad SDK and consent, and the same URL is in the store listing. Release is blocked until the page serves the policy.
- [ ] All six languages are `AI-reviewed only` in `docs/l10n/ai-review-log.md`, and none is described as native-reviewed.
- [ ] The combined compliance review (PRD OQ-7) is done, or the Product Owner's waiver is recorded. Until then, there is no "no data collected" claim.
- [ ] A release signing key is configured. Today `android/app/build.gradle.kts` signs release builds with the debug key.
- [ ] FEAT-018 FR-12 on a release-build export of `meta_camera.jpg` pulled with `adb`: `dart run tool/metadata/check_output.dart <file>` prints PASS for the JPEG and the PNG (AC-6.3). Until it does, C11 must not be relied on in store text.
- [ ] Preset library: `dart run tool/presets/freshness.dart`; 15–20 forms; each form older than 90 days accepted or fixed in the release record; no test entries; FEAT-014 display shipped (FEAT-011 FR-1, FR-21, release rule).

Build with ads (FEAT-025 FR-13, FR-34, F10):

- [ ] Play Console target audience has no under-13 group; "Contains ads" is declared; OQ-1 = option A (general audience 13+, non-personalised only, no age gate; Product Owner 2026-12-04).
- [ ] The Play Console advertising ID declaration matches the merged manifest (AD_ID declared, section 3).
- [ ] Data safety answers are taken from the vendor's disclosure for the pinned SDK versions and match section 2; every [Hypothesis] there is confirmed or corrected first. No "no data collected" claim (C7 is false with ads).
- [ ] Release-candidate capture on a real phone with the release build: S1, S2 (consent required or refused: no ad host), S5, S6 (ad-free and unknown: no consent or ad host, zero app-UID bytes over a cold start and 60 s idle) and S7. This is the only device evidence for C12 and C16, because FEAT-025-T23 was cut (Product Owner, 2026-12-05). Proxy reset to `:0` or `null` afterwards.
- [ ] The consent form's language in each of the six app languages is recorded (vendor text or English fallback, OQ-11).
- [ ] The combined compliance review (FEAT-025 OQ-15) result, or the Product Owner's waiver, is recorded.
- [ ] Vendor console: non-personalised ads only (C14); maximum content rating G; OQ-6 blocked categories set; banner refresh off; the UMP consent message is published for the EEA, the UK and Switzerland.
- [ ] Release ad IDs: `checkAdIdsRelease` passes with the real app ID and banner ID from the git-ignored local files or CI variables; nobody taps a live ad (FEAT-025 FR-37).
- [ ] After launch: Android vitals (ANR and crash rate) checked against the last ad-free baseline in the first week.
- [ ] DPI wording (FEAT-010 FR-12): in-app strings in all six languages, the store listing and the privacy policy say nothing that suggests the DPI label gets a file accepted or improves the picture.

## 7. Carried requirements (FR-19)

These are copied verbatim from the FEAT-016 PRD. Each owner copies its part into its own PRD at `/draft-prd`, and the product-analyst brief for those PRDs reads this section (tech OQ-T3).

| Owner | Requirement | Status |
|---|---|---|
| FEAT-025 (ads) | **(a) FEAT-025 ads:** ad code lives in one allow-listed folder (FR-9); no ad request before valid consent; the ad slot collapses when offline and no core step waits on the ad or consent network; no ad view on a screen that shows photo pixels (crop, check, result) [Assumption: placement is FEAT-025's decision]; the SDK receives no image, URI, path, name or measured value; the register, inventory and explainer ads part change in the same change (placeholder text: "This app shows ads from [AD_NETWORK_PLACEHOLDER]. Ads may use your device's advertising ID [PLACEHOLDER per SDK disclosure]. ExactSize never gives ads your photos."); Data safety follows the pinned SDK vendor's disclosure. | To copy into owning PRD at /draft-prd |
| FEAT-013 (preset updates) | **(b) FEAT-013 presets:** the fetch sends no user data, device identifier or query parameter; the file is signed and verified; failure offline is silent and bundled presets stay usable; one allow-listed folder; the explainer states what is fetched and from where; the label is updated [Fact](docs/roadmap.md, FEAT-013 row). | To copy into owning PRD at /draft-prd |
| FEAT-027 (counters) | **(c) FEAT-027 counters:** local-only or opt-in, listed in the explainer, never counting explainer opens. | To copy into owning PRD at /draft-prd |

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-27 | First version, from PRD 1.0 section 10 (FEAT-016-T11) |
| 0.2 | 2026-11-27 | Offline row "Pick a preset" and the preset library release check (FEAT-011-T06) |
| 0.3 | 2026-11-28 | Offline row "Pick a preset: source note" (FEAT-014-T10, NFR-3); no new claim, permission or data item |
| 0.4 | 2026-11-29 | Claim C11 (saved file carries no location, camera model or time taken; FEAT-018-T10, FR-11, AC-6.1), Location inventory note, FR-12 release-checklist line. Explainer key privacyFileDetails translated via `/l10n-translate`; FEAT-016 PRD 1.2 approved 2026-11-29; decision logged. No new permission, SDK, network call or data item |
| 0.5 | 2026-12-05 | FEAT-025-T22 (F10, F11), through the FR-12 procedure: claims C12 to C16 with check types (C1, C5, C6, C7 already carry their ads-build columns); data inventory gains a draft ads column from the vendor disclosure ([Hypothesis] rows, page [PLACEHOLDER]); permission table now lists the ads build (aapt2 on the release APK, application ID renamed); offline rows for the ads build; release checklist rows for FEAT-025 FR-13 and FR-34, the policy URL, vendor console and Android vitals. Explainer Ads part translated (T21); FEAT-016 PRD 2.0 approved 2026-12-05; decision logged |
| 0.6 | 2026-12-05 | FEAT-026-T11 (FEAT-016 3.0 B6, approved at D1): claim C17 (Google Play handles the payment; ExactSize never sees payment details) with its check, cited by `adFreePayNote`. The other B6 items (C16 wording, inventory and permission rows, checklist) follow in FEAT-026-T18 and T20 |
| 0.7 | 2026-12-05 | FEAT-026-T18 (FEAT-016 3.0 B6, B7, approved at D1): C16 reworded ("Once your purchase is confirmed on this phone...", PRD OQ-6) with FEAT-026 code tests, the S5 device check and the 10 s first-start limit; C17 checks named; data inventory rows for the purchase flag and the Billing Library's diagnostic logger [Hypothesis]; permission table row for BILLING (equal to the FEAT-026-T06 `aapt2` output); offline rows for a cold start with an ad-free cache and for Buy and Restore offline |
| 0.8 | 2026-12-05 | FEAT-010-T08: wording rule for the DPI label (FR-12) under section 1 and a release-checklist line; no new claim, permission, data item or offline row |
