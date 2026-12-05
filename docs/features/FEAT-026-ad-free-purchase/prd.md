---
id: FEAT-026
title: Paid ad-free upgrade (one-time purchase)
status: Approved
version: 1.0
updated: 2026-12-05
links: [ROADMAP, BRIEF, RESEARCH, FEAT-016, FEAT-016-CLAIMS, FEAT-019, FEAT-025, ADR-001, ADR-006, ADR-007, ADR-008, PRIVACY-POLICY]
---

# FEAT-026 — Paid ad-free upgrade (one-time purchase)

## 1. Overview
FEAT-026 lets a user pay once, through Google Play, to remove ads. It owns the ad-free entitlement that FEAT-025 reads: it buys, restores, caches (so it works offline), re-checks (so refunds apply) and reports one of three states (`unknown`, `notAdFree`, `adFree`) through the read-only interface FEAT-025 defined [Fact](lib/features/ads/domain/ad_free.dart). It adds one screen ("Remove ads") reached from the Ads section of the privacy explainer. It never nags. **Release:** MVP (R1 Phase B), Should, roadmap effort 1.5 pw kept until `/tech-plan` [Fact](docs/roadmap.md, FEAT-026 row).

**State of record.** The paid tier is a one-time, non-consumable purchase that removes ads for good; it replaces the yearly subscription (Product Owner decision 2026-12-04) [Fact](docs/product/vision.md v1.6, Business model). Store billing only; ads and the purchase ship together in the first public release [Fact](docs/product/vision.md, Business model). The roadmap row says "Remove ads and unlock extras", but no extra is defined anywhere (OQ-1). This PRD therefore specifies ad removal only.

**Contract inherited from FEAT-025 (Implemented):** FR-26 to FR-28 (interface, states, mid-session change; FR-8's 1 s removal rule is the model for FR-22), FR-15 (no ad on the purchase or restore screen), NFR-12 (ad-free dominance), claim C16 and the string `adsRemoved` [Fact](docs/features/FEAT-025-ads-consent/prd.md). It also closes CR-5 (a bound on `unknown`) and follow-up 3 [Fact](docs/features/FEAT-025-ads-consent/tasks.md, "Follow-ups", item 3).

## 2. Problem statement
**Who:** free-tier users who dislike ads (the Product Owner's target is 1–2% of monthly active users paying [Assumption](docs/product/vision.md, Success metrics)); the Product Owner, who needs revenue because ad income in the main markets is probably small [Assumption](docs/product/vision.md, Assumptions).
**Pain:** (1) FEAT-025 ships ads, so without FEAT-026 the user has no way out and C16 ("ads stay off after the purchase") has nothing behind it [Fact](docs/features/FEAT-016-on-device-privacy/claims.md, C16). (2) FEAT-025 fails closed while the state is `unknown` and has no timeout, so FEAT-026 must bound `unknown` or a paying user could wait forever, and a free user could get no ads [Fact](docs/features/FEAT-025-ads-consent/tech.md, section 5.3). (3) The app has no backend and no accounts, so the entitlement must come from the store and work offline [Fact](docs/product/vision.md, Constraints).
**Evidence on pricing norms is thin.** Competitors reviewed use ads plus subscriptions on iOS (one lists Pro at $2.49/mo or $8.99/yr, batch capped at 5 free); a tracker estimates IAP beats ads for one India app (weak); "no one-time unlock found among those reviewed, so unknown" [Fact](docs/research/competitors.md, UX patterns and Market notes). The one-time model rests on the Product Owner's decision and a [Hypothesis] that it suits the main markets better than auto-renewal [Fact](docs/product/vision.md, Business model).
**Why now:** the first release ships ads and the purchase together; FEAT-025 is done and waits on this feature for C16, `adsRemoved` and the real entitlement [Fact](docs/features/FEAT-025-ads-consent/tasks.md, Open item 10).
**What users should feel:** a clear, honest, once-only offer they find when they look for it, and then silence: no prompts, no ads, no consent form, and it keeps working offline.

## 3. Goals & success metrics
Targets marked [Assumption] are starting points for the Product Owner. No in-app measurement of purchases is built (FR-23); conversion comes from Play Console reports [Fact](docs/product/vision.md, Success metrics: "Store revenue reports").

| Goal | Metric | Target |
|---|---|---|
| A paying user sees no ads | Ad-network requests in a network capture after a confirmed purchase (release build, real phone, test purchase) | 0 |
| `unknown` is short (CR-5) | Time from cold start to a definitive state: with a cache; with no cache | ≤ 1 s; ≤ N = 10 s [Assumption] |
| Works offline | Cold start offline with a cached purchase: state and ad-free behaviour | `adFree`, no consent, no SDK call |
| No nagging | Places that offer the purchase outside the user-opened Remove-ads screen | 0 (source test) |
| Core flow untouched | Core steps (pick to share) that call or wait on billing | 0 |
| Revenue (outside the app) | Paid conversion, monthly active users | ≥ 1–2% [Assumption](docs/product/vision.md) |

**Non-goals (R1):** subscriptions or any recurring plan; consumables; a second tier; "extras" (OQ-1); in-app coupons, promo codes or discounts; Family-library sharing; server-side receipt validation, real-time store notifications or any backend; accounts or sign-in; payment through any route other than Google Play; in-app purchase analytics; price experiments; iOS (keep the interface store-neutral, plan no iOS work [Fact](docs/product/vision.md, Platforms)).

## 4. User stories
- **US-1** As a free user, I want to remove ads with one payment, so that I can finish my task without ads.
  - **AC-1.1** Given I am `notAdFree`, online, and Google Play can sell the product, when I open Remove ads, then I see the price in my currency exactly as Google Play formats it, a Buy button and a Restore button, and no ad.
  - **AC-1.2** Given the Remove-ads screen, when I tap Buy and complete the payment in Google Play's sheet, then within 1 s of returning the screen says "Thank you. Ads are removed.", the pick screen slot is gone within 1 s (FEAT-025 FR-28) and no restart is needed.
  - **AC-1.3** Given Google Play's sheet is open, when I cancel or press Back, then I return to the screen with no message and Buy still works.
  - **AC-1.4** Given the product cannot be loaded (no Play Store, outdated Play, no network, region not sold, product inactive), when I open the screen, then within 10 s Buy is replaced by one neutral message, Restore stays, and nothing crashes.
  - **AC-1.5** Given Google Play says I already own the product while the app shows `notAdFree`, when I tap Buy, then the app treats it as a restore: I become `adFree`, I see the thank-you line, and I am not charged again.
  - **AC-1.6** Given the purchase just completed, when Google Play's acknowledgement call fails, then I stay `adFree` and the app retries at each verification (FR-8, FR-9).
- **US-2** As a user who paid before and now has a new phone, a reinstall or cleared data, I want my purchase back without paying again, so that I do not lose what I bought.
  - **AC-2.1** Given I own the product on my Google account, I am online and the app has no cache, when the app starts, then without any tap it reports `adFree` within N s and no ad, consent form or SDK start happens first.
  - **AC-2.2** Given automatic restore did not finish, when I tap Restore purchase and a purchase exists, then I become `adFree` and see the thank-you line; nothing is charged.
  - **AC-2.3** Given no purchase exists on this Google account, when I tap Restore, then I see "No purchase found for this Google account." and my state is unchanged.
  - **AC-2.4** Given I am offline or Google Play is unavailable, when I tap Restore, then I see the neutral unavailable message, my state is unchanged and I can retry.
  - **AC-2.5** Given a different Google account is active in Google Play on this phone, when verification runs, then the entitlement follows that account (FR-11).
- **US-3** As a paying user with a poor or no connection, I want the app to stay ad-free offline, so that the purchase never depends on the network.
  - **AC-3.1** Given an `adFree` cache and airplane mode, when I cold-start the app, then the state is `adFree` within 1 s and there is no consent request, no SDK initialise call, no slot and no ad-network traffic (FEAT-025 AC-5.1).
  - **AC-3.2** Given an `adFree` cache and no successful verification for a very long time (test: clock moved forward one year), when I cold-start, then I am still `adFree`.
  - **AC-3.3** Given verification fails with any error or no answer, when it ends, then the cache is unchanged.
  - **AC-3.4** Given Google Play Billing throws, hangs or is missing, when I use pick, target, crop, compress, check, Save and Share, then every step completes with no billing-related wait, error or message.
- **US-4** As a user who pays by a slow method (for example cash or carrier billing [Hypothesis]), I want clear status and no double charge, so that I know what happens.
  - **AC-4.1** Given Google Play reports my payment as pending, when I return to the screen, then I see "Your payment is pending. Ads are removed when it completes.", I stay `notAdFree` and ads work as before.
  - **AC-4.2** Given a pending payment completes while the app is closed, when I next open the app online, then it becomes `adFree` within N s and the purchase is acknowledged.
  - **AC-4.3** Given a pending payment completes while the app is open, when the app is told or I reopen the screen, then I become `adFree` and the slot is removed within 1 s.
  - **AC-4.4** Given a pending payment fails or expires, when the app next verifies, then I stay `notAdFree`, the pending note is gone and Buy works again, with no extra message.
  - **AC-4.5** Given a payment is pending, when I open the screen, then Buy is not offered a second time for the same product.
- **US-5** As the Product Owner, I want refunded purchases to stop granting ad-free, and a refunded user to get normal ad rules again, so that revenue and trust are both protected.
  - **AC-5.1** Given an `adFree` cache and a successful online check that no longer lists the purchase as bought, when verification ends, then the cache becomes `notAdFree`, `changes` emits `notAdFree`, and the next ad-eligible visit applies the FEAT-025 consent rules (FEAT-025 AC-5.4). No dialog or message appears.
  - **AC-5.2** Given I am offline when a refund happens, when I use the app, then nothing changes until a later successful check.
  - **AC-5.3** Given the check returns an error or no answer, when it ends, then the cache is unchanged (a false revoke is worse than a late one).
- **US-6** As any user, I want no sales prompts, so that nothing gets between me and my deadline.
  - **AC-6.1** Given any session, when I use any core screen (pick, target, crop, result, error), then no dialog, snackbar, banner, badge, notification or inline text offers the purchase.
  - **AC-6.2** Given I open Remove ads and leave without buying, when I use the app later, then I am never asked again or reminded.
  - **AC-6.3** Given I am `notAdFree`, when I open the Ads section of the explainer, then I find one "Remove ads" row, and it is the only entry (FR-17).
  - **AC-6.4** Given any state of the Remove-ads screen (loading, price, pending, done, error, unavailable), when it is shown with or without a photo loaded earlier, then it has no ad view and makes no ad request (FEAT-025 FR-15).
- **US-7** As a user starting the app for the first time, possibly offline, I want the app to decide "ads or no ads" within a known time, so that it is never stuck.
  - **AC-7.1** Given a cache exists, when the app cold-starts, then a definitive state (`notAdFree` or `adFree`) is reported within 1 s.
  - **AC-7.2** Given no cache and Google Play answers, when the app cold-starts, then the definitive state is reported within N s (N = 10 [Assumption]) and is saved to the cache.
  - **AC-7.3** Given no cache and Google Play gives no answer (offline, missing, error, or N s pass), when the earlier of "error" or N s is reached, then `notAdFree` is reported, it is not saved as verified, and verification retries (FR-9).
  - **AC-7.4** Given the state is `unknown`, when FEAT-025 runs, then it makes no consent request, no SDK call and shows no ad (FEAT-025 AC-5.3).
  - **AC-7.5** Given a definitive state was reported in this process, when billing later fails, then the state never returns to `unknown`.
  - **AC-7.6** Given an unverified `notAdFree` and a later answer "owned", when the answer arrives, then `adFree` is emitted and the slot is removed within 1 s.
- **US-8** As the Product Owner preparing release, I want gates, a register, a privacy policy and a checklist that match what billing does, so that store answers are honest and the build cannot drift.
  - **AC-8.1** Given the release build and `flutter test`, when billing is added, then the manifest allow-list, reviewed package lists and source scan change only as FR-24 says, each with a note, and the FEAT-016 change log records them.
  - **AC-8.2** Given the claims register, when I open it, then C16 is re-checked, a payment claim exists with a check type, and the data inventory shows the purchase flag (FR-26).
  - **AC-8.3** Given the privacy policy page, when the purchase ships, then section 5 describes it without placeholders (FR-29).
  - **AC-8.4** Given a release-candidate capture on a real phone with a test purchase, when I run it, then the ad-free state shows zero ad-host traffic over a cold start and 60 s idle (FR-28).
- **US-9** As a user of any of the six languages, I want the screen short and plain in my language, so that I understand what I am buying.
  - **AC-9.1** Given each launch language, when I open Remove ads, then all ExactSize strings are present, sentences are at most 20 words, the price is shown by Google Play's own formatting, and no string claims native quality.
  - **AC-9.2** Given Arabic at 200% font on 360x640, when I open the screen, then it is right-to-left, the price and currency are not clipped or reordered, and TalkBack reads it in order.
  - **AC-9.3** Given TalkBack, when the state changes (pending, done, error), then the change is announced once.

## 5. User flows
**A. Buy.** Pick screen, privacy entry, explainer, Ads section, "Remove ads" row, Remove-ads screen (loading, then price). Buy, Google Play sheet, pay. Back on the screen: acknowledge, cache `adFree`, emit `adFree`, thank-you line. Back to pick: no slot.
**B. First start with no cache (CR-5).** Start: report nothing yet (`unknown`, FEAT-025 waits) and connect to Google Play after the first frame. Answer "owned" → cache and report `adFree`. Answer "not owned" → cache and report `notAdFree`. Error, Play missing or N s → report `notAdFree` (unverified, not saved), keep retrying.
**C. Start with a cache.** Read the cache (≤ 1 s), report it, then verify in the background after the first frame (FR-9). A different answer replaces the cache and is emitted.
**D. Restore.** Remove-ads screen, Restore purchase, query: found → `adFree` and thank-you; none → "No purchase found..."; no answer → unavailable message.
**E. Pending.** Buy, Play returns PENDING → pending note, stay `notAdFree`. Completion is picked up by the next verification (cold start, resume after 24 h, screen open, Restore) or a purchase update while the app runs.
**F. Refund.** A later successful check no longer lists the purchase → cache `notAdFree`, emit, FEAT-025 applies its normal rules. Silent.
**G. Offline.** Cached state is served. Buy and Restore show the unavailable message; everything else works.

## 6. Functional requirements
| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | The app shall sell exactly one product: a one-time, non-consumable in-app product `[PLACEHOLDER: product ID]` bought through Google Play Billing. The app shall never consume it. No subscription, second tier or consumable exists in R1. | US-1 | Must |
| FR-2 | FEAT-026 shall implement `AdFreeEntitlement` (FEAT-025 FR-26): `current` never throws and is served from the local cache, offline too; `changes` never errors and emits only when the value changes. Release builds shall register this implementation in get_it as the only `AdFreeEntitlement`. `AlwaysNotAdFree` stays for tests and the debug override (FR-27). | US-3, US-7 | Must |
| FR-3 | **Bound on `unknown` (CR-5).** `unknown` shall be reported only from process start until the first definitive state. A definitive state (`notAdFree` or `adFree`) shall be reported (a) within 1 s of process start when a valid cache exists; (b) with no valid cache, as soon as Google Play answers, and at the latest N s after process start, N = 10 [Assumption]. If Google Play gives an error (billing unavailable, service unavailable, network error, developer error) or no answer by N s, FEAT-026 shall report `notAdFree`, shall not write it to the cache as verified, and shall keep retrying (FR-9). "No valid cache" means: fresh install, reinstall, new phone, cleared data, unreadable or unknown-version cache, another Android user or profile. | US-7 | Must |
| FR-4 | After the first definitive state in a process, FEAT-026 shall never report `unknown` again. An internal failure keeps the last definitive state. FEAT-026 shall not change FEAT-025's fail-closed rule (no consent request, no SDK start, no ad while `unknown`) and shall not ask FEAT-025 for a timeout. | US-7 | Must |
| FR-5 | The cache shall live in app-private storage, excluded from cloud backup and device transfer (FEAT-016 FR-17), and shall hold only: the state (`adFree` or `notAdFree`), the time of the last definitive verification, and a format version. It shall hold no purchase token, order ID, account name or email, price, device ID or any other personal data. An unreadable or unknown-version file shall be treated as no cache, silently. | US-3 | Must |
| FR-6 | The cache shall be written only on a definitive answer: Google Play responds OK and lists the product in PURCHASED state (`adFree`), or responds OK and does not list it (`notAdFree`). An error, no answer, a PENDING purchase or a UI callback shall never change the cache. | US-3, US-5 | Must |
| FR-7 | The price shall be shown exactly as the formatted string Google Play returns for the user's region. The app shall not hardcode, convert, round, compare, discount or compute a price. If Play returns no price, Buy shall not be shown (FR-16). | US-1 | Must |
| FR-8 | The entitlement shall become `adFree` only when a purchase of the product is in PURCHASED state (never PENDING or unspecified). The app shall acknowledge each such purchase; the grant shall not wait for the acknowledgement, and unacknowledged purchases shall be retried at every verification until acknowledged [Hypothesis: Play refunds purchases not acknowledged within 3 days]. | US-1 | Must |
| FR-9 | Verification (query of owned purchases) shall run (a) once per cold start after the first frame, (b) when the app returns to the foreground and the last definitive verification is older than 24 h [Assumption] or lies in the future, (c) when the Remove-ads screen opens, (d) on Restore, (e) after a failed attempt, at the next trigger, or with back-off of at least 60 s while the app is open. At most one query shall run at a time. No tight retry loop and no polling timer shall exist. Verification shall never block the UI or the core flow. | US-2, US-4, US-5 | Must |
| FR-10 | The Remove-ads screen shall offer Restore purchase: found → `adFree` and the thank-you line; not found (OK and absent) → "No purchase found for this Google account."; error or no answer → the unavailable message. Restore shall be idempotent, free and repeatable. On a first start with no cache the same restore runs automatically (FR-3, FR-9a), with no tap. | US-2 | Must |
| FR-11 | The entitlement shall follow the Google account that is active in Google Play on the phone. ExactSize shall keep no account, shall not choose the account and shall not use obfuscated account or profile IDs. The screen shall say this in one short sentence. `adsRemoved` ("Ads are removed on this phone.") shall stay unchanged: it states the phone's current state, not a per-device promise (OQ-5). | US-2 | Should |
| FR-12 | When a verification that responded OK no longer lists the product as PURCHASED, the cache shall change to `notAdFree` and `notAdFree` shall be emitted. No dialog, message or notification shall follow. | US-5 | Must |
| FR-13 | For a PENDING purchase the app shall keep `notAdFree`, show the pending line and not offer Buy again. Completion shall be picked up by FR-9 or a purchase update, even if the app was closed meanwhile. A failed or expired pending purchase shall silently return the screen to the Buy state. | US-4 | Must |
| FR-14 | If the user cancels or leaves Google Play's sheet, the app shall return to the screen with no message and no follow-up prompt. | US-1, US-6 | Must |
| FR-15 | If Google Play reports "already owned", the app shall run the restore path (FR-10) and show the thank-you line. | US-1 | Should |
| FR-16 | If billing is unavailable (no Play Store, outdated Play, no network, region not sold, product not found, empty price, any error code), the screen shall show one neutral message in place of Buy within 10 s, keep Restore, never crash, never loop and never open a second dialog. | US-1, US-2 | Must |
| FR-17 | The only entry to the Remove-ads screen shall be one row "Remove ads" in the Ads section of the privacy explainer, directly below "Ad choices", shown when the state is `notAdFree` or `unknown`. When `adFree`, the row shall be replaced by the existing static `adsRemoved` text (FEAT-025 FR-27). The screen shall be a route (not a dialog), reached from app start in at most 3 taps. | US-6 | Must |
| FR-18 | No dialog, snackbar, banner, badge, notification, interstitial, splash, onboarding step or inline text shall offer the purchase anywhere else: not after export, not on a count of uses or days, not on cold start, not when an ad fails, not after leaving the screen. No countdown, "limited time", scarcity or guilt wording. A source test shall find exactly one navigation to the Remove-ads route. The pick-screen ad slot carries no "Remove ads" link in R1 (OQ-3). | US-6 | Must |
| FR-19 | The Remove-ads screen, in every state, shall have no ad view and make no ad request (FEAT-025 FR-15). Its folder shall be added to `photoScreenDirs` in `test/ads/placement_test.dart` and covered by the placement allow-list's deny-by-default rule (FEAT-025 FR-14), with a synthetic photo loaded in the app. It shows no user pixels. | US-6 | Must |
| FR-20 | The screen shall hold only: title, one benefit sentence, price and Buy, Restore purchase, one payment sentence, one account sentence, and a status area. No external link, WebView, form field or image of the user. | US-1 | Must |
| FR-21 | No core step (pick, target, crop, compress, check, Save, Share, explainer) shall call billing, wait for it or show a billing message. Billing connects after the first frame. A billing exception, hang or crash shall be caught inside FEAT-026 and mapped to "no answer". | US-3 | Must |
| FR-22 | On a purchase made during a session, `adFree` shall be emitted within 1 s of Google Play's sheet returning PURCHASED, so FEAT-025 removes the slot within 1 s with no restart (FEAT-025 FR-28). | US-1, US-4 | Must |
| FR-23 | ExactSize shall not persist, log, display or transmit a purchase token, order ID, price, account or device ID; these may exist in memory only as long as needed to acknowledge and verify. Logs hold short status codes only (FEAT-016), for example `billing_unavailable`. FEAT-026 shall make no network call of its own, add no analytics and give the ad SDK and the consent platform nothing (FEAT-025 FR-22). | US-8 | Must |
| FR-24 | In the same change that adds billing, the FEAT-016 change procedure shall run (FEAT-016 FR-12, claims.md section 4): the manifest allow-list and its providers, services and `queries` checks (FEAT-016 FR-8, F2) take the entries the pinned billing library merges [Hypothesis: the `com.android.vending.BILLING` permission, a billing activity and a Play Store `queries` entry], each with a note; the Dart and Gradle reviewed lists (FEAT-016 FR-10) take the billing package with a network and data note; billing code lives in one new folder, and the source scan (FEAT-016 FR-9) is exempted for it only if the scan flags it, recorded in the FEAT-016 change log; claims, data inventory, explainer and translations are updated; the Product Owner approves; the decision is recorded. | US-8 | Must |
| FR-25 | All strings shall be in `lib/l10n/app_en.arb` with an `@description` that names any claim ID, translated through `/l10n-translate` (status `AI-reviewed only`). The price is an ICU placeholder passed through untouched; bidi isolates are added in code. Sentences are at most 20 words. Strings that make a claim join the key list in `test/privacy/privacy_copy_test.dart` [Fact](test/privacy/privacy_copy_test.dart, ads key list). Draft copy is in section 8. | US-9 | Must |
| FR-26 | Claims (section 10): C16 shall be re-checked against this PRD and its wording decided (OQ-6); one new claim for the payment shall be added; the data inventory shall gain the purchase-flag row; each through claims.md's procedure, and each with a check type. | US-8 | Must |
| FR-27 | Billing shall sit behind an interface with a fake for tests. The debug-only override (`EXACTSIZE_ADS_ENTITLEMENT`, ignored in release builds [Fact](lib/features/ads/data/ads_module.dart)) shall keep working in debug builds. Tests shall cover: each state and the bound (FR-3), cache read and write rules (FR-5, FR-6), grant only on PURCHASED (FR-8), refund (FR-12), pending (FR-13), restore (FR-10), no `unknown` after a definitive state (FR-4), no ad on the screen (FR-19), one navigation (FR-18). | US-8 | Must |
| FR-28 | The release checklist shall be updated: S5 (ad-free) is captured on a real phone with the release build and a Google Play test purchase [Hypothesis: license-tester accounts]; S6 (`unknown`, 60 s idle) cannot occur in a release build once FR-3 holds, so it stays a debug-override capture plus the controller test. A purchase test record (buy, cancel, pending, refund, restore, offline, no-Play phone) shall be kept. | US-8 | Must |
| FR-29 | Section 5 of the privacy policy draft shall be activated and corrected as in section 10 before release. | US-8 | Must |
| FR-30 | The purchase shall unlock only ad removal. The interface exposes only the ad-free state; the Play listing, product name and every string promise ad removal and nothing else, until OQ-1 is decided. | US-1 | Must |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | Reading the cache and reporting the state takes ≤ 1 s from process start on the reference phone (Realme 2 Pro [Fact](docs/features/FEAT-016-on-device-privacy/claims.md, section 5)). Billing set-up after the first frame adds ≤ 50 ms [Assumption] to time-to-first-frame (measured before and after). |
| NFR-2 | Offline | With a cache, every state, the explainer row and the screen work offline for any length of time. Buy and Restore offline show the unavailable message within 10 s. No spinner runs longer than 10 s. |
| NFR-3 | Reliability | A billing error, cache corruption, a killed process mid-purchase or a lost connection mid-purchase never crashes and never loses a paid entitlement: the next verification re-finds the purchase. |
| NFR-4 | Security | No secret, key or credential ships in the app. The entitlement can be forged on a rooted phone (edit the cache); this is accepted because the loss is ads, not data [Assumption] (OQ-7). No client-side licence check beyond Google Play Billing's own results. |
| NFR-5 | Privacy | ExactSize's own code makes no network call for billing; payment data stays with Google Play; no purchase data goes to the ad code. |
| NFR-6 | Accessibility | Targets ≥ 48 dp; TalkBack reads the price with its currency and announces pending, done and error once; focus order follows reading order; state is never colour-only. |
| NFR-7 | Localisation | Six languages (en, es, pt-BR, hi, id, ar); Arabic is right-to-left with Western digits where the app controls them (the price follows Google Play's formatting); no truncated price at 200% font on 360x640. |
| NFR-8 | Ad-free dominance | When `adFree`: no SDK initialise call, no consent request, no ad-network traffic from the next cold start (FEAT-025 NFR-12). After a mid-session purchase an already-started SDK may stay in memory until the process ends but makes no further request [Fact](docs/features/FEAT-025-ads-consent/tasks.md, Open item 5). |
| NFR-9 | Battery and data | At most one billing query per trigger (FR-9); no polling. |
| NFR-10 | Compatibility | Works on Android 9 (API 28) and above [Fact](docs/adr/ADR-001-app-stack.md); on a phone with no Play Store the app runs, shows ads per FEAT-025, and shows the unavailable message. |
| NFR-11 | Dependencies | One billing plugin or bridge, pinned to an exact version, in the reviewed lists (FR-24). No other new third-party code. The choice is a Stage 6 ADR. |
| NFR-12 | Traceability | Every string and claim maps to a claim ID or a check type (FEAT-025 NFR-8 pattern). |

## 8. Validation rules
There is no user text input. The rules below cover data from Google Play and the cache.

| Field / input | Rule | Result / message key |
|---|---|---|
| Billing response code | Only OK is definitive. Any other code is "no answer". | Cache untouched; `adFreeUnavailable` where the user acted |
| Purchase state | PURCHASED grants; PENDING shows pending; anything else is ignored | `adFreePending` for PENDING |
| Product ID of a purchase | Must equal the configured ID `[PLACEHOLDER]`; others are ignored | none |
| Price string | Non-empty, from Google Play; empty → no Buy | `adFreeUnavailable` |
| Acknowledgement | Required for each PURCHASED purchase; retried until it succeeds | none |
| Cache file | Known format version, state is `adFree` or `notAdFree`; otherwise treated as no cache | none (silent) |
| Cache verification time | If in the future, verify now; the state value still counts | none |
| Debug override | Ignored in release builds | none |

**Draft English copy (for impeccable and `/l10n-translate`; keys new unless marked).**

| Key | Text | Claim |
|---|---|---|
| `adFreeRow` | Remove ads | |
| `adFreeTitle` | Remove ads | |
| `adFreeBenefit` | Pay once. ExactSize shows no more ads. | C16 |
| `adFreeBuy` | Remove ads for {price} | |
| `adFreeRestore` | Restore purchase | |
| `adFreePayNote` | Google Play handles your payment. ExactSize never sees your card details. | C17 |
| `adFreeAccountNote` | Your purchase belongs to your Google account. On another phone, tap Restore purchase. | |
| `adFreeChecking` | Checking your purchase… | |
| `adFreePending` | Your payment is pending. Ads are removed when it completes. | |
| `adFreeDone` | Thank you. Ads are removed. | C16 |
| `adFreeRestoreNone` | No purchase found for this Google account. | |
| `adFreeUnavailable` | Buying is not available right now. Try again later. | |
| `adFreeError` | Something went wrong. If you paid, tap Restore purchase. | |
| `adsRemoved` (existing) | Ads are removed on this phone. | C16 |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Fresh install, offline, no cache | `notAdFree` reported (unverified) at Play error or N s; no ad can load offline anyway; retry at the next trigger (FR-3, FR-9) |
| Paid user reinstalls, online | Play answers "owned" within N s; `adFree`; FEAT-025 never starts consent or the SDK (it waits while `unknown`) |
| Paid user reinstalls, Play slower than N s | `notAdFree` (unverified) after N s; ads may start; when Play answers, `adFree` within 1 s, slot removed, SDK stays loaded until process end. Documented leak window, rare [Hypothesis] |
| Paid user reinstalls offline, goes online mid-session | Ads need a consent form and network; FEAT-025 asks once per cold start and does not reopen a failed form this session [Fact](docs/features/FEAT-025-ads-consent/prd.md, AC-1.2, AC-6.3), so ads normally wait for the next cold start, where FR-3 applies |
| Clear data, or another Android user or work profile | No valid cache: same as a fresh install, restore runs by itself |
| Cache unreadable or corrupt | Treated as no cache, silent |
| Refund while offline | Unseen until the next successful verification (accepted) |
| Refund while the app runs | Seen at the next trigger; `notAdFree` emitted; FEAT-025 consent rules apply at the next ad-eligible visit |
| Google account removed or switched in Play | OK and absent → `notAdFree`; the user can switch back and tap Restore. A false revoke while Play is signed out is a risk to test [Hypothesis] |
| Shared phone (cyber café) | Entitlement is per Google account on that phone; the café buys once with its own account; customers do not matter |
| User taps Buy while PENDING | Not offered again (AC-4.5) |
| Acknowledgement fails (offline right after paying) | `adFree` stays; retried at each verification; if never acknowledged Play may refund after 3 days [Hypothesis], and the next verification then revokes. Accepted |
| Process killed mid-purchase | Next verification finds PURCHASED, grants and acknowledges |
| App backgrounded while Play's sheet is open | Result handled on return; no app timeout cancels it |
| No Play Store (sideloaded, other app store), outdated Play, region not sold, product inactive | Billing unavailable reported at once; `notAdFree` immediately; unavailable message on the screen |
| Clock changed | No effect on the state (no expiry); only the 24 h cadence moves (FR-9b) |
| Rooted phone edits the cache | Accepted (NFR-4) |
| Mid-session purchase, SDK already loaded | Slot removed ≤ 1 s, no further requests; NFR-12 fully from next cold start |
| Rapid state flips (refund, then Restore) | Last definitive answer wins; one query at a time (FR-9) |
| Price string with currency symbols in RTL | Rendered in a bidi isolate; not reordered (NFR-7) |

## 10. Compliance & data privacy
- **Money / payments involved? PCI-DSS scope?** Yes, money moves, but only through Google Play Billing. The app has no card field, no WebView, no payment form and receives no card number, expiry or CVV; Google Play's own sheet takes the payment [Hypothesis: the sheet runs outside the app's UI]. So no card data reaches ExactSize, and PCI-DSS scope for the app is nil [Assumption](docs/product/vision.md, Compliance scope), to be confirmed in the combined review. ExactSize holds no merchant credential. The Play Console merchant profile and payout account are the publisher's own and never appear in the app or repo `[PLACEHOLDER]`. If a user photographs a card, the image stays opaque bytes (FEAT-025 FR-22).
- **Bangladesh Bank requirements that apply:** none engaged for the app itself, because no payment instrument, wallet or money transfer is operated by ExactSize [Assumption](docs/product/vision.md, Compliance scope) [Hypothesis](docs/research/competitors.md, Market notes). No circular was checked. Three flags, all [Hypothesis] and unverified: (1) Bangladeshi users paying a foreign-currency Google Play charge with a local card may be limited by Bangladesh Bank rules on international card use and by their bank; whether Play bills in local currency or offers carrier billing there is unknown, so conversion in that market may be lower than elsewhere and the Product Owner should test a real purchase on a Bangladeshi account; (2) foreign-currency payouts to a publisher account in Bangladesh and their tax treatment are the publisher's finance matter (same flag as FEAT-025 OQ-15); (3) consumer-tax treatment of digital sales is handled by Google Play as the seller of record in many countries [Hypothesis], so the publisher's own duty needs a finance or legal check. None changes the app; all go into the combined compliance review (OQ-8).
- **Personal data collected, purpose, retention, consent:**
  - **By ExactSize:** a yes/no flag and a verification timestamp, on the phone, to remember that ads are removed (FR-5). No account, name, email, order ID, purchase token or price is stored or logged (FR-23). Retention: until the user clears app data or uninstalls; excluded from backup (FEAT-016 FR-17), so a new phone restores through Google Play. Consent: none needed for the flag [Hypothesis, legal reading in the combined review]. The flag is not personal data about identity, but it reveals that this phone paid [Assumption].
  - **By Google Play:** payment, purchase history and the Google account, under Google's own terms and privacy policy. ExactSize never receives them.
  - **Purchase token and order ID:** held in memory only to acknowledge and verify (FR-23). A purchase token is an opaque identifier tied to an order at Google [Hypothesis], so ExactSize avoids storing it.
  - **Ad SDK:** receives no purchase or entitlement information (FEAT-025 FR-22); the app also never tells the SDK which state it is in beyond not starting it.
- **Data safety and privacy policy impact:** the Play Data safety form shall be checked for "Purchase history" under financial info: ExactSize's own code collects none off-device and the billing library belongs to Google, so the expected answer is "not collected by the app" [Hypothesis, verify against Google's current Data safety guidance before the form is filled; OQ-8]. The "Personal info, financial info" row of the inventory now says: a local yes/no purchase flag, never leaves the phone through ExactSize. Privacy policy section 5 [Fact](docs/legal/privacy-policy.md) is activated (remove the placeholder guard) and adds: the purchase belongs to the Google account and can be restored; ExactSize keeps only a yes/no flag on the phone and does not receive name, email, card details or purchase ID; refunds are handled by Google Play. Sections 2 (information kept) and 7 (retention) each gain one line for the flag. The policy must also still say that ExactSize's own code does not use the internet [Fact](docs/legal/privacy-policy.md, section 3), which stays true because billing runs through Google Play.
- **Store and policy inputs [Hypothesis, verify before release]:** digital purchases must use Google Play Billing; no external payment link or alternative checkout (FR-20); product title and description match "Remove ads"; no deceptive or repeated purchase prompts (FR-18); a Play Console in-app product exists, active and priced for the sold regions; billing needs a build uploaded to a Play test track and signed with the release or upload key (Open item 12 of FEAT-025: the release signing key is not set up).
- **Claims register changes (proposed; claims.md assigns final IDs through its change procedure):**

| ID | Plain claim | Status | Check type |
|---|---|---|---|
| C16 | After the one-time purchase, ads and the ad SDK stay off. Proposed wording: "Once your purchase is confirmed on this phone, ads and the ad software stay off." (OQ-6) | True once FEAT-026 ships; limit: the first N s of a first start with no cache and no Play answer (FR-3) | code test (FEAT-025 FR-27 tests plus FR-3, FR-4) and release-candidate capture S5 (FR-28) |
| C17 (new) | ExactSize never sees your payment details; Google Play handles the payment | True | source scan (no WebView, no card input) plus manual checklist (the sheet is Play's) |
| C1, C5, C7 | Unchanged. Logs stay short status codes (FR-23) | no change | existing |

  The `adFree*` keys and `adsRemoved` carry C16 or C17 in their `@description` (FR-25).
- **Privacy flags raised proactively:** (1) a new third-party library (Play Billing) enters the process and adds a permission and manifest entries, which FEAT-016's gates will fail on until FR-24 is done; (2) the "yes, this phone paid" flag is a small personal-data fact on the phone; (3) a paying user in the first N s of a first start with no cache may see ads (FR-3), the one case where C16 is not absolute, so the claim wording must carry the limit or the Product Owner must accept the narrower default (OQ-4); (4) shared phones: the flag follows the phone's Google account, not the customer; (5) no remote kill switch or refund push (no backend), so refunds apply late; (6) translations are `AI-reviewed only`, so purchase, pending and error wording could mislead in a language [Hypothesis]; keep it short and plain; (7) a purchase prompt shown during a deadline task is a trust risk, hence FR-18.
- Sensitive values in examples use `[PLACEHOLDER]` (product ID, price, merchant profile, test-account names). No real price, ID, token or credential appears in this document.

## 11. Dependencies
- **FEAT-025 (Implemented):** interface and states [Fact](lib/features/ads/domain/ad_free.dart); `AdsModule` today registers `AlwaysNotAdFree` or a debug override [Fact](lib/features/ads/data/ads_module.dart), and FEAT-026 supplies the release registration (FR-2); `ads_controller` waits while `unknown` and does not time out (this PRD supplies the bound); the Ads section (`ads_section.dart`) gains the "Remove ads" row (FR-17), which is a small FEAT-025 UI change, recorded in its change log; T18's FR-15 test gains the new screen. FEAT-025 files FEAT-026 may import: its domain interface only [Fact](docs/features/FEAT-025-ads-consent/tech.md, section on who may import the ads folder).
- **FEAT-016 (Implemented, PRD 2.0 approved 2026-12-05):** change procedure, manifest gate (FR-8), source scan (FR-9), reviewed lists (FR-10), backup exclusion (FR-17), claims.md (C16, new C17, inventory row, permission table, release checklist: S5, S6 and the purchase test record).
- **FEAT-019:** translation workflow for about 12 new keys in 5 languages.
- **FEAT-001:** pick screen unchanged; no new entry there (OQ-3).
- **Design:** the Remove-ads screen is designed with impeccable, lean, before building (CLAUDE.md, Product Owner decision 2026-11-20). Non-visual work (entitlement, cache, billing wrapper, strings) can start first.
- **Stage 6 inputs:** billing library choice (a Flutter plugin or a small Kotlin bridge in the ADR-006/007 pattern) and a new ADR; a spike on what Google Play returns offline, signed out and for pending purchases [Hypothesis items above]; the merged-manifest diff; the effort re-estimate (roadmap E 1.5 pw, likely lower [Hypothesis]).
- **External:** Play Console: developer and merchant profile, the in-app product, regional price points, a test track, licence-tester accounts; release signing key (FEAT-025 Open item 12); the combined compliance review (FEAT-025 OQ-15); the privacy page live (FEAT-025 Open item 8).
- **Roadmap and docs (proposals only, not edited):** FEAT-026 row: "unlock extras" wording (OQ-1) and effort at `/tech-plan`; `decisions.md` row of 2026-11-18 says "decide regional pricing before the FEAT-026 PRD" (OQ-2). `docs/features/FEAT-025-ads-consent/tasks.md` follow-up 3 and Open items 5 and 10 are answered here; no FEAT-025 text needs to change except the Ads-section row.

## 12. Open questions
- [x] **OQ-1 "Unlock extras" is undefined. Decided 2026-12-05 by the Product Owner: ad removal only (FR-30); any extras get their own PRDs later.** The roadmap row says "Remove ads and unlock extras" [Fact](docs/roadmap.md, FEAT-026 row), but no feature in the roadmap depends on FEAT-026 except FEAT-025, and the vision says only that a yearly Pro tier may come later, once recurring extras (batch, AI) exist [Fact](docs/product/vision.md, Business model). **Recommended default:** R1 sells ad removal only (FR-30), named "Remove ads"; the row's "extras" wording is dropped; each future extra gets its own PRD, and the Product Owner decides then whether it is included in this one-time purchase (a lifetime promise with a cost), sold separately, or kept for the later yearly Pro tier. Selling "extras" that do not exist would mislead buyers and break store policy [Hypothesis].
- [ ] **OQ-2 Price and regional price points.** Decided "before the FEAT-026 PRD" on 2026-11-18 [Fact](docs/product/decisions.md, line 20), still open [Fact](docs/product/vision.md, Business model). **Recommended default:** approve the PRD with `[PLACEHOLDER: price]`; the app shows only Google Play's string (FR-7), so price is Play Console configuration with no code change; the Product Owner sets one base price and lower points for low-income regions before release, and moves the decision to the release checklist. Non-blocking for the PRD, blocking for release.
- [ ] **OQ-3 Where the offer lives, and conversion.** **Recommended default:** one row in the Ads section only (FR-17); no link in the ad slot, no prompt (FR-18). Trade-off: hidden entry points may miss the 1–2% target [Assumption]; adding a passive "Remove ads" text link under the banner (only while an ad shows) would change FEAT-025's pick layout and its "nothing moves" rule. Revisit with Play Console conversion data after launch.
- [ ] **OQ-4 First start with no cache and no Play answer.** **Recommended default:** `notAdFree` at the earlier of a Play error or N = 10 s, not cached as verified, retry (FR-3). Reason: the case is rare, and ads and consent need the network anyway. Alternative: stay `unknown` (fail closed, the C16 claim stays absolute) at the cost of no ads for first-run offline users and a missing bound that CR-5 asks for. A spike should show how often Play answers offline [Hypothesis: Play answers from its own cache].
- [ ] **OQ-5 "On this phone" wording and account scope.** One-time purchases follow the Google account, not the device [Hypothesis]. **Recommended default:** keep `adsRemoved` unchanged (true for this phone, no re-translation) and say the account rule on the purchase screen (`adFreeAccountNote`). Answers FEAT-025 Open item 10 and ai-review-log item 4.
- [ ] **OQ-6 C16 wording.** **Recommended default:** change C16 to "Once your purchase is confirmed on this phone, ads and the ad software stay off", through the claims procedure, so the first-start limit is part of the claim.
- [ ] **OQ-7 Tamper resistance.** **Recommended default:** accept (NFR-4): no server, no key check. Revisit only if piracy shows in revenue.
- [ ] **OQ-8 (before release) Combined compliance review additions:** the Data safety "purchase history" answer; Bangladesh Bank and international card limits for Bangladeshi buyers; payout and tax; PCI-DSS reading. **Recommended default:** add to FEAT-025 OQ-15's review; no code impact expected.
- [ ] **OQ-9 Revoke caution.** Revoke on the first successful "absent" answer (default, FR-12), or only after two? A false revoke costs trust; a late revoke costs one ad-free user. **Recommended default:** first answer, and the spike checks Play's behaviour when signed out.
- [ ] **OQ-10 Verification cadence.** 24 h on foreground plus cold start (FR-9) [Assumption]. Fine unless the spike shows queries are costly.
- [ ] **OQ-11 Billing library (Stage 6).** Plugin or bridge; ADR needed. No product impact.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First draft (Proposed). Closes FEAT-025 CR-5; contract from FEAT-025 FR-15, FR-26 to FR-28, NFR-12 and C16; extras left open (OQ-1) |
| 1.0 | 2026-12-05 | Approved by the Product Owner. OQ-1 decided: the purchase unlocks ad removal only (FR-30); extras get their own PRDs. Other open questions keep their recommended defaults; OQ-2 (price) must be decided before release |
