---
id: ADR-008
title: Ad SDK and consent platform — Google Mobile Ads Flutter plugin with Google UMP, no mediation
status: Approved
version: 1.0
updated: 2026-12-04
links: [FEAT-025, FEAT-025-TECH, FEAT-016, FEAT-026, ADR-001, ADR-006, ADR-007]
---

# ADR-008 — Ad SDK and consent platform (CMP)

Format: lightweight [MADR](https://adr.github.io/madr/).

## Context
FEAT-025 (Approved 1.0) adds one adaptive banner on the pick screen, shown only after the consent platform allows ads, and only when the user is not ad-free [Fact](docs/features/FEAT-025-ads-consent/prd.md, FR-1, FR-14, FR-19, FR-27). PRD OQ-9 leaves the SDK and CMP choice to this ADR, with the default "one network, one CMP, no mediation". OQ-1 is decided as option A: general audience 13+, non-personalised ads only, no age gate [Fact](prd.md, OQ-1).

Constraints that make this costly to reverse:
- The SDK runs in the app process with network access. It sets the Data safety rows, the advertising ID question, the merged-manifest permissions and the claims register (FEAT-016 C1, C5, C6, C7) [Fact](docs/features/FEAT-016-on-device-privacy/claims.md).
- Every FEAT-016 gate must be widened for it: the permission allow-list, the source-scan exemption and both reviewed dependency lists [Fact](android/app/build.gradle.kts; test/privacy/whole_tree_scan_test.dart; tool/privacy/reviewed_packages.txt).
- The consent text is vendor text in six languages (PRD OQ-11), and the consent state lives in the vendor's storage (FR-5).
- Switching later means new disclosures, new store answers and a new consent re-ask for every user.

The app today has no INTERNET permission, no SDK and no WebView [Fact](claims.md, section 3). Stack: Flutter 3.50.1, Riverpod, get_it, minSdk 28 [Fact](pubspec.yaml; ADR-001). The project already uses small Kotlin bridges where Dart cannot reach the platform (ADR-006, ADR-007).

No web research was done for this ADR. Every statement about SDK versions, APIs or behaviour below is a [Hypothesis] until the Stage 7 spike (FEAT-025 tech plan, section 13) confirms it.

## Decision drivers
- **Consent first:** no ad request and no SDK start before the CMP allows it; a refusal stops all ad requests (FR-1, FR-4, FR-25).
- **Certified CMP** for EEA, UK and Switzerland, where the ad network requires one (FR-1).
- **Non-personalised only**, with no child flag set by ExactSize (FR-11), all set in one function (FR-12).
- **Smallest footprint:** fewest permissions, providers, packages and Gradle modules; ad code in one folder (FR-23, FR-24, FR-33, NFR-7).
- **Ad-free means off:** no SDK start-up and no traffic when ad-free (FR-25, NFR-12).
- **Solo developer:** least native code; testable with a fake behind one Dart interface.
- **iOS later** should not be blocked (PRD non-goals).
- **Cost:** no paid CMP, no server.

## Options considered

### Option A — Google Mobile Ads Flutter plugin (`google_mobile_ads`) with Google's User Messaging Platform (UMP) through the same plugin (recommended)
- **What it is:** one Google-maintained Flutter plugin. It wraps the Google Mobile Ads SDK for banners and UMP for consent, through a Dart API (`ConsentInformation`, `ConsentForm`, `MobileAds`, `BannerAd`, `AdWidget`) [Hypothesis].
- **Good:**
  - One vendor and one integration. UMP is Google's own TCF CMP and is listed as Google-certified for EEA, UK and Switzerland [Hypothesis].
  - The CMP region logic is the vendor's, as FR-6 asks. The consent and privacy-options forms are hosted by the vendor and come in many languages [Hypothesis, checked per AC-9.3].
  - Pure Dart API: all ExactSize ad code sits in `lib/features/ads/` (FR-24), with no Kotlin, and it is fakeable behind one `AdsPlatform` interface.
  - Supports iOS later with the same Dart code [Hypothesis].
  - Free.
  - Exposes the anchored adaptive banner size before load [Hypothesis], which the slot needs to keep controls still.
- **Bad:**
  - UMP reports only `unknown`, `required`, `notRequired` and `obtained`. It has no "refused" status, and after a TCF refusal it may still report `canRequestAds() == true` so that Google can serve "limited ads" [Hypothesis]. FR-4 needs no requests after a refusal, so ExactSize must read the TCF purpose-1 consent signal itself (tech plan, section 5.2) or the PRD must change (tech plan CR-1).
  - The plugin pulls extra Dart packages (likely `webview_flutter` and its platform packages) [Hypothesis]. The SDK pulls many Gradle modules (play-services-ads and its -lite, -base, -identifier and measurement-related modules, UMP, androidx.work, browser, webkit) [Hypothesis].
  - It declares permissions: INTERNET, ACCESS_NETWORK_STATE, `com.google.android.gms.permission.AD_ID`, possibly the Privacy Sandbox `ACCESS_ADSERVICES_*` permissions and the WorkManager permissions [Hypothesis].
  - It may register start-up content providers and receivers (an SDK init provider, androidx.startup) that run at process start, even for ad-free users [Hypothesis].
  - The banner is a platform view backed by a WebView, which costs memory and frame time [Hypothesis].
  - The app must declare an ad network app ID in the manifest, or the SDK crashes at start [Hypothesis].

### Option B — Native Kotlin bridge to the same Google SDK and UMP (ADR-006 and ADR-007 pattern), banner as our own platform view
- **Good:**
  - Full control of start-up timing.
  - Kotlin can read the TCF SharedPreferences keys directly.
  - No `webview_flutter` Dart packages, and no Flutter plugin registrant entry.
  - It follows a bridge pattern the project already tests.
- **Bad:**
  - About 400–600 lines of hand-written Kotlin [Assumption]: consent calls, init, banner lifecycle and a hand-written `PlatformViewFactory`.
  - Ad code would live in `android/app/src/main/kotlin` as well as Dart, which breaks FR-24's single folder unless the FEAT-016 scan also exempts a Kotlin file.
  - iOS later would mean a Swift rewrite.
  - It has the same SDK permissions, providers and data collection as A, so there is no privacy gain.
  - It is the most build and maintenance work for one banner.

### Option C — `google_mobile_ads` for ads plus a separate third-party TCF CMP SDK [Hypothesis: several certified commercial CMPs offer Flutter or Android SDKs]
- **Good:**
  - Richer consent UI and configuration.
  - Some CMPs offer server-side consent logs, which may help the "consent proof" question (PRD section 10, OQ-15).
  - Its status API may expose an explicit "rejected" state.
  - Easier to add mediation later.
- **Bad:**
  - A second third-party SDK: more data collection, more reviewed-list entries, more Data safety rows and a second vendor's privacy policy.
  - Commercial CMPs are often paid above a usage tier [Hypothesis].
  - Two vendors' consent signals must agree. Hosted consent logs are a server-side copy of consent, which goes against the spirit of FR-5 (no consent record of our own).
  - More integration and test work, against PRD OQ-9's default.

### Option D — Another ad network's Flutter SDK with its own CMP
- **Good:** possibly a different revenue profile in the target markets [Hypothesis: research has no eCPM data].
- **Bad:**
  - No evidence in `docs/research/` favours another network.
  - Certification of a bundled CMP and Flutter plugin maturity are unknown.
  - Revenue data is missing for every network, so there is no basis to prefer it.
  - It is listed so that the choice is explicit. It is not studied further.

Not an option: shipping without ads. Ads and the ad-free purchase both ship in R1 (Product Owner decisions, vision v1.6).

## Decision
Recommend **Option A**: `google_mobile_ads` with Google UMP through the same plugin, one network, no mediation, pinned to exact versions. The plugin is the only third-party ad code, and it is imported only inside `lib/features/ads/data/` (FEAT-025 tech plan). Option A gives a certified CMP, a vendor-managed region decision and the smallest amount of our own code. Its gaps can be closed inside the ads folder or by gates:
1. **Refusal.** ExactSize treats a TCF purpose-1 refusal as `refused`, with no ad requests (tech plan, section 5.2). If reading the TCF signal proves infeasible in the spike, the Product Owner chooses between Option B's Kotlin read (one small exempt Kotlin file) and a PRD change that accepts Google's limited ads after a refusal (tech plan CR-1).
2. **Start-up providers and extra permissions** are listed by the merged-manifest gate, then disabled or allowed one by one through the FEAT-016 change procedure (tech plan, FEAT-016 change requests F1–F3).
3. **Non-personalised:** the request flag plus the vendor-console setting, checked in the spike (tech plan, section 13, V5).

**Main alternative:** Option B, if the spike shows that the plugin cannot defer start-up or cannot keep auto-init off. Same SDK, so the privacy and Data safety position is unchanged; more Kotlin.

Final once the Product Owner approves.

## Consequences
- **Easier:**
  - One vendor disclosure fills the Data safety form and the claims register (FR-31, FR-34).
  - Consent text, regions and languages are the vendor's.
  - Swapping the SDK later touches only the ads folder, the Gradle block, the lists, the register and the explainer part (NFR-11).
- **Harder:**
  - FEAT-016's "ExactSize never uses the network" gates become "only the ads folder and the reviewed SDK may".
  - Each SDK update can add a permission, provider or `queries` entry. The gate fails, and a person reviews it (FR-23).
  - The publisher depends on one vendor's console for content controls (OQ-6) and has no remote switch.
  - A WebView-backed banner adds memory pressure on 2 GB phones. The memory matrices are rerun (NFR-2).
- **Stage 7 must verify** (each a spike row in the tech plan, section 13):
  - the exact `google_mobile_ads` version compatible with Flutter 3.50.1, Dart 3.14, minSdk 28 and the current AGP, and the UMP and Mobile Ads SDK versions it pulls;
  - the merged release manifest: permissions (including AD_ID and any `ACCESS_ADSERVICES_*`), providers, receivers, services, `queries` and `<property>` entries;
  - which components auto-start at process start, whether they make any network call, and how to switch them off (manifest flags, `tools:node="remove"` on a provider, or the plugin's own settings);
  - the request mechanism for non-personalised ads (an `npa` flag or extra) and how TCF signals interact with it in the EEA;
  - the published test app ID and test banner unit ID, and the rule that recognises them (shared publisher prefix);
  - whether UMP exposes a refused state, and where the TCF keys are stored (`IABTCF_gdprApplies`, `IABTCF_PurposeConsents`);
  - the UMP debug geography and test-device settings for emulator tests;
  - behaviour without Google Play services (the CI API 28 emulator image);
  - 16 KB page alignment of any native library the SDK adds (the existing CI step);
  - the Dart runtime closure and the Gradle module list.
- **Follow-up:**
  - FEAT-016 change requests F1–F11 (tech plan, section 12), each with Product Owner approval.
  - A publisher account, app and ad unit in the vendor console, and a consent message for the EEA, UK and Switzerland [PLACEHOLDER IDs].
  - Revisit if mediation, iOS or option C of PRD OQ-1 (child-directed treatment) is chosen.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-04 | First draft (FEAT-025 Stage 6) |
| 1.0 | 2026-12-04 | Approved by the Product Owner: Option A (`google_mobile_ads` with Google UMP, one network, no mediation) |
