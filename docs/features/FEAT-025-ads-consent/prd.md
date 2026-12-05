---
id: FEAT-025
title: Ads with consent flow
status: Implemented
version: 1.2
updated: 2026-12-05
links: [ROADMAP, BRIEF, RESEARCH, ADR-001, FEAT-001, FEAT-005, FEAT-014, FEAT-016, FEAT-019, FEAT-026, FEAT-027]
---

# FEAT-025 — Ads with consent flow

## 1. Overview
FEAT-025 funds the free tier with one ad banner that is shown only on screens that never display the user's photo or signature, and only after the ad consent state allows it. It adds a consent management platform (CMP) flow, an "Ad choices" entry to change or withdraw the choice, and a read-only hook to the ad-free state that FEAT-026 owns. The core flow (pick, crop, compress, check, export) never waits on an ad, a consent form or the network. **Release:** MVP (R1 Phase B), Should, roadmap effort 2.0 pw [Fact](docs/roadmap.md, FEAT-025 row); this draft expects more, see OQ-12.

**State of record (the roadmap row text is stale, see section 11).** Ads and the one-time ad-free purchase both ship in the first public release [Fact](docs/product/vision.md v1.6, Business model; docs/roadmap.md v1.5, R1 Phase B). The roadmap row still recommends a "no-ads MVP" and mentions ATT; both are superseded (merge decision 2026-11-18; Android first, no ATT in R1 [Fact](docs/roadmap.md, change log 0.6 and 0.7)). Phase B exit criteria that this PRD must satisfy: "ads shown only after valid consent (CMP, COPPA/Families handling)" and "store privacy labels match the ads SDK's real data collection (not 'no data collected')" [Fact](docs/roadmap.md, Milestones).

**Product Owner decisions already taken that this PRD follows** (all 2026-11-26, FEAT-016 approval [Fact](docs/product/decisions.md, FEAT-016 row)): OQ-2 both ad states are valid; OQ-7 no "no data collected" claim until the combined compliance review; OQ-9 FEAT-025 adopts "no ads on screens that show photo pixels"; OQ-1 the privacy claim is app-scoped ("ExactSize never uploads").

## 2. Problem statement
**Who:** every free-tier user; the Product Owner, who needs revenue without breaking the privacy promise; students and applicants, some possibly under 13 [Assumption](docs/product/vision.md, Compliance scope).
**Pain:** (1) The free tier needs revenue, but ad revenue in the main markets is probably small [Assumption](docs/product/vision.md, Assumptions), so ads must be cheap to build and cheap to defend. (2) The ad SDK is the main privacy exposure: it collects device identifiers, so it needs consent in some regions and honest store labels [Fact](docs/product/vision.md, Compliance scope). (3) Competitors are ad-heavy: one regional app is 100% ad-supported per a tracker; one iOS review and one G2 review complain of ads; an ad-supported iOS app claims "no data collected" while another declares tracking [Fact](docs/research/competitors.md, A2 and Gap 2, Medium confidence).
**Why it matters now:** the ad-free purchase (FEAT-026) has no meaning without ads; the privacy claims shipped in six languages (FEAT-016) become false the day an SDK is added unless the change is controlled [Fact](docs/features/FEAT-016-on-device-privacy/prd.md, section 2); and no consent, ad or age handling exists yet.
**What users should feel:** ads are small, honest and out of the way of the one task (get a file accepted by the portal before the deadline). Ads that load late, move buttons or appear next to a face photo would break trust and the under-30-second goal [Fact](docs/product/vision.md, Success metrics).

## 3. Goals & success metrics
Targets marked [Assumption] are starting points for the Product Owner to adjust. No in-app measurement of ads or consent is built (FR-36), so behaviour metrics come from the ad vendor console and Play Console.

| Goal | Metric | Target |
|---|---|---|
| Ads only after valid consent | Ad-network requests seen in a network capture before the CMP allows ads (fresh install, each consent state) | 0 |
| Ad-free means no SDK | Ad-network requests or SDK start-up when the user is ad-free (capture on a cold start) | 0 |
| Core flow never blocked | Core-flow rows passing with ads on, in airplane mode, with ad failure and with consent form unreachable | 100% of rows |
| No ads on photo screens | Screens that show or decode user pixels with an ad view or ad request | 0 |
| No user data to the SDK | Image, URI, path, name, measured value, form or preset field in an ad request (static test plus capture) | 0 |
| Start-up cost | Added time to an interactive pick screen versus the ad-free build, 2 GB emulator profile | at most 300 ms [Assumption] |
| Honest labels | Contradictions between claims register, explainer, store listing and Data safety answers at release | 0 |
| Plain words, six languages | Own ad and consent strings through `/l10n-translate`, status `AI-reviewed only`; sentences at most 20 words | 6 of 6 languages |
| Revenue baseline (business) | Ad revenue per 1,000 sessions, fill rate and consent rate from the vendor console, first 30 days | record a baseline; no target [Assumption]: research has no eCPM data |
| Rating guard | Store rating while ads are live; "ads" complaints in reviews | at least 4.5 [Fact](docs/product/vision.md); complaints tracked by hand |
| Paid conversion (owned by FEAT-026) | Ad-free purchases per monthly active user | 1-2% [Assumption](docs/product/vision.md, Success metrics) |

**Non-goals:**
- iOS: no ATT, no App Store labels, no iOS SDK work (iOS is later) [Fact](docs/product/vision.md, Platforms). The SDK choice should not block iOS later [Hypothesis].
- No interstitial, app-open, rewarded, native or video ads unless the Product Owner chooses otherwise (OQ-3).
- No ad mediation or second network at launch (OQ-9).
- No personalised ads in R1 (OQ-1 default).
- No custom-built consent UI; no age gate (OQ-1 default).
- No analytics, counters or A/B tests (FEAT-027 owns any local-only counters).
- No purchase, restore or entitlement storage (FEAT-026); this PRD defines only how FEAT-025 reads the state.
- No drafting of the legal privacy policy and no legal advice; this PRD supplies inputs and flags questions.
- No visual design; the slot and the Ad choices entry are designed later with impeccable, and the Product Owner is told first [Fact](CLAUDE.md, Implementation).

## 4. User stories
- **US-1** As a user where the law requires a choice about ads, I want a short, plain consent choice before ads use my device data, so that I stay in control.
  - **AC-1.1** Given a fresh install, online, not ad-free, and the CMP reports consent required, when the pick screen is interactive, then the consent form opens over it, and no ad request has been made.
  - **AC-1.2** Given the form is open, when I refuse ("Do not consent"), then no ad request is made and the pick screen is fully usable. Back does not close the vendor form; I answer it to continue (CR-12). If the form cannot load, it does not reopen in this session.
  - **AC-1.3** Given the form is open, when I accept, then my choice is saved on the phone, ads may load on the next ad-eligible screen visit, and I am not asked again until the CMP reports consent required again.
  - **AC-1.4** Given the CMP reports consent not required for my region, when the pick screen shows, then no form appears and an ad may load (non-personalised, FR-11).
  - **AC-1.5** Given the app was opened by a photo shared in from another app, when the app starts, then no form opens over the photo flow; it waits until the pick screen shows. Known limit (CR-7): if a photo is shared in while the form is already open, the form stays on top until I answer it; the photo flow then continues unchanged.
- **US-2** As a user on an ad-eligible screen, I want the ad to stay out of the way, so that I can finish my task.
  - **AC-2.1** Given consent allows ads, I am online and not ad-free, when a banner loads on the pick screen, then it appears in the slot and no button, text or control moves.
  - **AC-2.2** Given the ad fails to load, times out, has no fill or I am offline, when the screen shows, then the slot has zero height and shows no placeholder, spinner or message.
  - **AC-2.3** Given the soft keyboard is open on an ad-eligible screen, when the slot would be visible, then it is hidden.
  - **AC-2.4** Given I tap Gallery, Camera or Choose from files, when the next screen starts, then the ad view has been released before that screen draws.
  - **AC-2.5** Given TalkBack is on, when I move focus across the pick screen, then the slot is announced once as an advertisement, never traps focus, and the privacy control and pick buttons keep their reading order.
- **US-3** As a user with a photo or signature on screen, I want no ad and no ad SDK access to it, so that my identity-sensitive image stays mine.
  - **AC-3.1** Given any screen that shows or decodes my photo or signature (crop, and the result screen in running, failure, check and export states), when it is visible, then it has no ad view and makes no ad request.
  - **AC-3.2** Given any ad request, when it is built, then it holds only the allow-listed constants of FR-22 and nothing derived from the image, file, target, preset, form, export or screen state.
  - **AC-3.3** Given a new screen is added later, when it does not appear on the placement allow-list, then it shows no ad (deny by default, FR-14).
- **US-4** As a user, I want to see, change or withdraw my ad choice at any time, so that consent is not a one-time trap.
  - **AC-4.1** Given the app is open, when I go from the pick screen to the privacy explainer and tap "Ad choices", then the CMP options form opens, in at most 3 taps from app start.
  - **AC-4.2** Given I withdraw consent in that form, when I return, then any ad view is removed within 1 second and no further ad request is made.
  - **AC-4.3** Given I am offline and tap "Ad choices", when the form cannot open, then I see one short neutral message and the rest of the app works.
  - **AC-4.4** Given I open the Ads section, when I tap the policy link, then the privacy policy opens in the system browser (offline, the browser shows its own page); if no app can open the link, I see the neutral message and nothing else breaks (CR-3).
- **US-5** As a user who bought the ad-free upgrade, I want no ads, no consent prompts and no ad SDK, so that the purchase does what it says.
  - **AC-5.1** Given FEAT-026 reports ad-free at cold start (from its local cache, offline too), when the app starts, then no consent request, no SDK initialise call, no slot and no ad-network traffic happen. SDK components declared in the manifest may be created at process start, without network use (CR-11).
  - **AC-5.2** Given I buy the upgrade during a session, when FEAT-026 reports ad-free, then the slot is removed within 1 second without a restart and no further ad request is made.
  - **AC-5.3** Given FEAT-026 has not yet reported a state (unknown), when the app starts, then no consent request and no ad request happen until it reports.
  - **AC-5.4** Given a purchase is refunded and FEAT-026 reports not ad-free, when the next ad-eligible screen shows, then the normal consent rules of US-1 apply.
- **US-6** As a user with a poor or no connection, I want ads and consent never to slow or block my work, so that a bad network never costs me my deadline.
  - **AC-6.1** Given airplane mode and a cold start, when I run pick, target, crop, compress, check, Save and Share, then every step completes with no ad- or consent-related wait, error or message.
  - **AC-6.2** Given the ad SDK or CMP throws, hangs or fails to start, when I use the app, then the core flow is unaffected and nothing user-visible appears.
  - **AC-6.3** Given the consent form URL or vendor service is unreachable, when the app starts, then no form, no message and no ad appear, and the next cold start tries again.
- **US-7** As a student (possibly under 13) or a parent, I want ads that do not track or profile me and an app that does not ask my age, so that using it is safe by default.
  - **AC-7.1** Given any user in any region, when an ad is requested, then it is requested as non-personalised, with no age, birth date or child flag set by ExactSize (OQ-1 default A).
  - **AC-7.2** Given the app has no age question, when I read every screen, then none asks for or stores my age.
  - **AC-7.3** Given the release checklist, when it is run, then it records the Play Console target-audience answer and ads declaration, and the Product Owner's choice on OQ-1.
- **US-8** As the Product Owner preparing the store listing, I want gates, a register and a checklist that match the ad SDK's real behaviour, so that the labels are honest and the build cannot drift.
  - **AC-8.1** Given the ads build, when the release build and `flutter test` run, then the manifest allow-list, the source scan exemption and the dependency lists are changed only as FR-23, FR-24 and FR-33 say, and the FEAT-016 change log records each change.
  - **AC-8.2** Given a release candidate, when I open the claims register, then C6 and C7 read false for the ads build, the new ad claims are listed with a check type, and the explainer ads part is present in six languages.
  - **AC-8.3** Given the pinned SDK version, when I fill the Data safety form, then every row maps to the vendor's published disclosure for that version, and no row says "no data collected".
  - **AC-8.4** Given a release candidate, when a network capture runs on a fresh install, then it shows zero ad-network requests before consent and zero when ad-free.
- **US-9** As a user of any of the six languages, I want consent, ad and privacy wording short and plain in my language, so that I understand the choice.
  - **AC-9.1** Given each launch language, when I open the Ads section and Ad choices, then all ExactSize strings are present, at most 20 words per sentence, and none claims native quality.
  - **AC-9.2** Given Arabic at 200% font on 360x640, when I open the Ads section, then it is right-to-left, nothing is clipped and TalkBack reads it in order.
  - **AC-9.3** Given each launch language, when the CMP form opens, then its language is recorded in the test record (vendor-supplied or fallback) and any gap goes to OQ-11.

## 5. User flows
**Flow A: ad request gate (the one rule).** An ad request is allowed only when all hold: entitlement is "not ad-free" (FR-27); the CMP says ads may be requested (consent obtained, or not required for the region) (FR-1); the screen's placement is on the allow-list and shows no photo pixels (FR-14, FR-15); the app is in the foreground and online.

```mermaid
flowchart TD
  S[Cold start] --> P[Pick screen interactive: nothing waits]
  P --> E{Entitlement from FEAT-026}
  E -- adFree --> N1[No consent, no SDK, no slot]
  E -- unknown --> N2[Wait quietly: no consent, no ads]
  E -- notAdFree --> C{CMP status, cached and refreshed if online}
  C -- required --> F[Form over the pick screen only]
  F -- accepted --> OK[May request ad]
  F -- refused or dismissed --> N3[No ad requests]
  C -- obtained or notRequired --> OK
  C -- unknown or offline with no cache --> N3
  OK --> L{Placement allowed, online, foreground}
  L -- yes --> B[Load banner, show only if loaded]
  L -- no --> N4[Slot collapsed]
```

**B. First launch where consent is required (online).** Pick screen is interactive at once. After entitlement resolves to not ad-free, the CMP status is refreshed; the form opens over the pick screen (timing per OQ-4). Accept: banner may load. Refuse or dismiss: no ads; the pick, target, crop and export steps are unchanged. Error flow: form fails to load, nothing shows, retry next cold start.

**C. First launch where consent is not required.** No form. The banner may load as non-personalised. Ad choices still opens an information view or the CMP's options form, whichever the CMP offers [Hypothesis].

**D. Offline cold start.** App starts as today. Cached entitlement applies. The CMP reports `unknown` on every cold start until its refresh returns, so offline no ad is requested, even with a stored answer (CR-13). No ad can load; the slot is collapsed; no message. When the network returns during the session, the next ad-eligible screen visit may load an ad (cap, FR-18).

**E. Change or withdraw.** Pick screen, privacy control, explainer, "Ad choices", CMP options form, change or withdraw, back to the pick screen. A banner already shown is removed within 1 second if consent no longer allows ads. Alternate: offline, neutral message (FR-9). Alternate: ad-free, the row shows static text (FR-27).

**F. Purchase during a session.** FEAT-026 reports ad-free; the slot is removed within 1 second; the ad view is released; no further request; the SDK is not started on later cold starts.

**G. Photo flow.** Pick, target, crop, compress, result: no ad on crop or result. The banner (if loaded) was released when leaving the pick screen. Returning to the pick screen after export is a new visit (cap, FR-18).

**H. Ad click-out.** The user taps the banner; the ad opens outside the app (browser or store); on return the app shows the same pick screen. If the system killed the app meanwhile, it restarts on the pick screen [Fact](docs/features/FEAT-016-on-device-privacy/prd.md, section 9, FEAT-001 FR-16).

## 6. Functional requirements
Requirements that depend on an open question are written for the recommended default and name the question.

| ID | Requirement | Story | Priority (MoSCoW) |
|---|---|---|---|
| FR-1 | The app shall use one CMP, integrated with the ad SDK, to decide whether ad requests are allowed. Ad requests are allowed only when the CMP reports consent obtained or consent not required for the user's region. The CMP shall be certified where the ad network requires it for EEA, UK and Switzerland users [Hypothesis: Google requires a certified CMP there; verify in Stage 6]. | US-1 | Must |
| FR-2 | The CMP status shall be refreshed at most once per cold start, off the critical path. Until the refresh returns, the status is `unknown` and no ad request is made, also when an answer is stored; so an offline cold start makes no ad request (CR-13). | US-1, US-6 | Must |
| FR-3 | The consent form shall open only over the pick screen, only after it is interactive, and never over crop, result, the privacy explainer, a FEAT-026 purchase screen or a photo flow started by a share-in. A share-in session defers the form until the pick screen shows. The app cannot close a form that is already open; a warm share-in that arrives while it is open continues underneath it (CR-7). Timing details (first launch or later) follow OQ-4. | US-1 | Must |
| FR-4 | If the user refuses or the form cannot load, the app shall make no ad request, show no message and not reopen the form in the same session. A refusal is read from the CMP's standard consent signal: TCF purpose 1 (store and/or access information on a device) not granted counts as refused, even when the CMP reports an answer and would allow limited ads (CR-1). Back does not close the vendor form (CR-12). The form is asked again on a later cold start while the CMP reports consent required, with no stored count (CR-2). | US-1, US-6 | Must |
| FR-5 | ExactSize shall keep no consent record of its own (no copy, timestamp, identifier or server log). Consent state lives in the CMP SDK's app-private storage. Because backup is off (FEAT-016 FR-17), a reinstall or restore asks again. When the CMP reports consent required again (expiry, vendor list change, region change), FR-3 applies again. | US-1 | Must |
| FR-6 | The region decision shall be made by the CMP only. ExactSize shall not read location, SIM, locale or IP to decide whether a form is needed, and shall request no location permission. | US-1 | Must |
| FR-7 | The privacy explainer screen (FEAT-016) shall end with an "Ads" section containing the ads sentences (FR-32) and an "Ad choices" row that opens the CMP options form (or, where the CMP offers none, a short information view). Touch target at least 48 dp. At most 3 taps from app start (OQ-7). | US-4 | Must |
| FR-8 | When the user changes or withdraws consent, any visible ad view shall be removed within 1 second and no ad request shall be made until the CMP allows ads again. | US-4 | Must |
| FR-9 | If the options form cannot open (offline, vendor error), the row shall show one short neutral message: "This can't open right now. Try again later." It shall not say or imply that ExactSize needs a connection (FEAT-016 FR-15, OQ-13). | US-4, US-6 | Must |
| FR-10 | The Ads section shall contain a privacy policy link [PLACEHOLDER URL, https only] that opens in the system browser on tap. The link is the only external link in the app and is never opened automatically. If no app can open the link, FR-9's message applies; offline, the system browser shows its own page (CR-3, OQ-10). | US-4 | Must |
| FR-11 | Under OQ-1 default A, every ad shall be requested as non-personalised, in every region. ExactSize shall set no child-directed or under-age-of-consent flag, collect no age or birth date and show no age gate. | US-7 | Must |
| FR-12 | The audience and personalisation settings shall be set in one function inside the ads folder, so that OQ-1 options B or C are a change of that function and the store declarations, not a redesign. | US-7 | Should |
| FR-13 | The release checklist shall record: Play Console target-audience age groups (under A: no under-13 group), the "contains ads" declaration, the advertising ID declaration consistent with the merged manifest, and the Product Owner's OQ-1 decision. | US-7, US-8 | Must |
| FR-14 | Ads shall be shown only through one `AdSlot` that takes an `AdPlacement` value from a reviewed list. Default list (OQ-3): the pick screen only. A screen not on the list shows no ad. Adding a value needs a change to this PRD. A test shall compare the list with a fixed expected set and scan that `AdSlot` is used only on listed screens. | US-3 | Must |
| FR-15 | No ad view and no ad request shall exist on: crop; every state of the result screen (running, failure, check, export); the privacy explainer and Ad choices; the consent form; a FEAT-026 purchase or restore screen; any error screen; any future screen that shows, decodes or previews user pixels (FEAT-020, FEAT-009, FEAT-012). A widget test shall render each route with a photo loaded and find no `AdSlot`. | US-3 | Must |
| FR-16 | The slot shall take space only after an ad has loaded. Its arrival shall not move or resize any control. It shall keep at least 16 dp [Assumption] from the nearest tappable control and clear the system gesture area. The slot shall be hidden while the soft keyboard is open. | US-2 | Must |
| FR-17 | On load failure, no fill, timeout (at most 10 s [Assumption]), offline, consent not allowing ads or ad-free state, the slot shall have zero height and show no placeholder, spinner, error text or retry button. | US-2, US-6 | Must |
| FR-18 | At most one ad request per screen visit, no automatic refresh, and at least 30 s [Assumption] between two requests for the same placement; within that window the slot stays collapsed. Values follow OQ-5. | US-2 | Should |
| FR-19 | The only ad format shall be one adaptive banner. No interstitial, app-open, rewarded, native or autoplay-with-sound ad, and no full-screen takeover (OQ-3). | US-2 | Must |
| FR-20 | The ad view shall be released before the next screen draws and whenever the app goes to the background. No ad view, WebView or ad memory shall be held during crop or compression. | US-2, US-3 | Must |
| FR-21 | The ad request shall carry the content controls chosen in OQ-6 (default: a general-audience content-rating cap and blocked sensitive categories set in the vendor console) and no other targeting value. | US-2 | Should |
| FR-22 | The ad request shall be built from fixed constants only: ad unit ID from build config, the banner size, the non-personalised flag (FR-11) in whatever form the SDK sends it (the plugin sends it as an `npa=1` network extra, CR-8) and the OQ-6 rating cap. It shall carry no keyword, content URL, location, other extras, image, URI, path, file name, measured value, target, preset, form, source or screen state. The builder shall take no argument from those features. A test shall check the allow-list of fields and the imports of the ads folder. | US-3 | Must |
| FR-23 | The merged-manifest allow-list (FEAT-016 FR-8) shall be widened only by the permissions the pinned SDK needs, each with a note. Expected set [Hypothesis, Stage 6 prints the merged manifest]: INTERNET, ACCESS_NETWORK_STATE and, if declared, AD_ID. The gate shall still fail on any location, phone-state, storage, camera, media or QUERY_ALL_PACKAGES permission and on any other new permission. Stage 6 shall also review merged `queries` entries. | US-8 | Must |
| FR-24 | All ad and CMP code shall live in one folder (for example `lib/features/ads/` [Hypothesis]) plus one Gradle block. The FEAT-016 source scan (FR-9) shall exempt only that folder, and the exemption shall be recorded in the FEAT-016 change log (its AC-6.3). The scan stays deny-by-default everywhere else. | US-8 | Must |
| FR-25 | Before the CMP allows ad requests, and always when the user is ad-free, the app shall not call the SDK's initialise method, make an ad-network request or read the advertising ID. SDK components declared in the manifest may be created at process start if they use no network (CR-11). If the SDK or a dependency auto-starts (for example through a manifest provider), Stage 6 shall disable that and record the override in the FEAT-016 change log. A network capture shall show zero ad requests in both cases (AC-8.4). | US-1, US-5 | Must |
| FR-26 | FEAT-025 shall read the ad-free state only through a read-only interface from FEAT-026: a current value and a change stream with exactly three values, `unknown`, `notAdFree`, `adFree`. The value shall be available offline from FEAT-026's local cache, shall never throw and shall never be written by FEAT-025. FEAT-025 shall ship a default implementation that returns `notAdFree` for tests and for a build where FEAT-026 is not integrated. | US-5 | Must |
| FR-27 | By state: `unknown`: no consent request, no SDK start, slot collapsed. `adFree`: no consent request, no SDK start, no slot; the Ad choices row shows only "Ads are removed on this phone." `notAdFree`: the normal rules apply. | US-5 | Must |
| FR-28 | A change to `adFree` during a session shall remove the slot within 1 second and stop requests, with no restart. A change back to `notAdFree` (refund) applies FR-1 to FR-4 at the next ad-eligible visit. If the interface fails at run time, the app shall treat the state as `unknown` (fail closed for ads). | US-5 | Must |
| FR-29 | Ad and consent calls shall run off the critical path: nothing awaits them before the first frame or inside any core step. Every call shall be guarded so that an exception, timeout or ANR-prone start in the SDK cannot reach the core flow. SDK start shall begin only after the first frame. | US-6 | Must |
| FR-30 | Ad and consent code shall log only enum outcome codes (for example consent required, form shown, load failed) with no exception text, URL or identifier. SDK debug logging shall be off in release builds. | US-6 | Must |
| FR-31 | At release, the claims register and data inventory (FEAT-016 `claims.md`) shall be updated through the FEAT-016 change procedure (FR-12): C6 and C7 false for the ads build; C1 and C5 qualified as in section 10; new claims C12 to C16 added; the "Device or other IDs" and related rows filled from the vendor disclosure. | US-8 | Must |
| FR-32 | The explainer shall gain one "Ads" part (title and body keys, `privacy*` naming) that follows FEAT-016 FR-19(a): names the ad network as literal text, states the advertising ID use per the vendor disclosure, and says ExactSize never gives ads the user's photos. It shall not exceed the FEAT-016 word and sentence limits for its own part, and the 160-word cap conflict is resolved through OQ-14. | US-8, US-9 | Must |
| FR-33 | The SDK and CMP packages shall be pinned to exact versions and added to the reviewed Dart and Gradle lists (FEAT-016 FR-10) with a network and data note each. | US-8 | Must |
| FR-34 | The release checklist (FEAT-016 FR-13) shall add: Data safety form filled from the pinned vendor disclosure; ads and advertising ID declarations; privacy policy URL [PLACEHOLDER]; the network capture of AC-8.4; test of the six form languages (AC-9.3); the combined compliance review result or the Product Owner's waiver (OQ-15). | US-8 | Must |
| FR-35 | New ARB keys (Ads title and body, Ad choices label, ad-free text, neutral message, policy link label, slot label, and `adsChoicesNotNeeded` for the short information view of FR-7, CR-4) shall be translated through `/l10n-translate` into es, pt (pt-BR), hi, id and ar, status `AI-reviewed only`, never "native-quality". They shall pass the FEAT-016 banned-phrase test (FR-5), with at most 20 words per sentence, no placeholders other than literal vendor names, and Western digits in Arabic [Fact](CLAUDE.md, Localization). Vendor CMP text is not ours and is never described as reviewed by us. | US-9 | Must |
| FR-36 | FEAT-025 shall build no analytics, counters or events for ads or consent. Revenue, fill and consent rate come from the vendor console, retention and ratings from Play Console. FEAT-025 shall expose a read-only `ConsentState` (`unknown`, `notRequired`, `required`, `obtained`, `refused`) with no timestamp or identifier, so that FEAT-027 can honour it; FEAT-027 decides its own use (local-only or opt-in). | US-8 | Should |
| FR-37 | Debug, CI and QA builds shall use the vendor's published test ad units and test-device settings; release builds shall use the real IDs from build config [PLACEHOLDER]. A build check shall fail a release with a test ID or a debug build with a real ID. Nobody shall tap live ads. | US-8 | Must |

## 7. Non-functional requirements
| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Performance | SDK and CMP start-up add at most 300 ms [Assumption] to time-to-interactive of the pick screen on the 2 GB emulator profile, compared with the ad-free build. The release size increase is recorded in the test record. |
| NFR-2 | Memory and stability | With the SDK started, the existing large-image matrices (FEAT-002 region decode, FEAT-004 compression) still pass on the 2 GB profile. Ads add no crash or ANR in the test matrix; Android vitals are compared with the previous release after launch [Assumption]. |
| NFR-3 | Offline / poor network | Whole feature degrades to nothing: collapsed slot, no spinner, no message, no wait (FR-17). Cold start offline takes the same path as today. Flaky networks change nothing in the core flow. |
| NFR-4 | Accessibility | Slot announced as an advertisement and never a focus trap; Ad choices row at least 48 dp; text scales to 200% without clipping on 360x640; contrast meets WCAG AA [Assumption: project target]; no meaning by colour alone. TalkBack on the vendor form is checked and recorded [Hypothesis: vendor forms are accessible]. |
| NFR-5 | Localisation | Six languages (en, es, pt-BR, hi, id, ar with RTL) [Fact](docs/product/vision.md, Platforms). Own strings through `/l10n-translate`, status `AI-reviewed only`; residual error risk is a [Hypothesis]. Short plain sentences, no idioms. Vendor form language coverage is verified, not assumed (OQ-11). |
| NFR-6 | Privacy | No image, URI, path, name, measured value, form or preset field reaches the SDK or CMP; no logs, crash text or counters carry ad or consent detail; verified by static test (FR-22) and network capture. |
| NFR-7 | Supply chain | SDK and CMP pinned, reviewed, on the reviewed lists; no other ad, analytics or crash SDK; ad code confined to one folder; no WebView in ExactSize's own code (the SDK's internal WebView is the SDK's). |
| NFR-8 | Traceability | Every ad, consent and privacy sentence and every Data safety row maps to a claim ID or a vendor-disclosure row with a check type. |
| NFR-9 | Compatibility | Android 9 (API 28) to latest [Fact](docs/adr/ADR-001-app-stack.md); same behaviour on every level. On devices without Google Play services the SDK may not work: ads and consent stay silent and the core flow is unchanged [Hypothesis, verify in Stage 6]. |
| NFR-10 | Test data | Vendor test ad units only; synthetic images and `[PLACEHOLDER]` values only; no real person's photo or signature in any fixture, screenshot or doc. |
| NFR-11 | Maintainability | Swapping the SDK or CMP touches only the ads folder, the Gradle block, the reviewed lists, the register and the explainer part, through the FEAT-016 change procedure. |
| NFR-12 | Ad-free dominance | When ad-free, there is no SDK initialise call, no consent request and no ad-network traffic; SDK components declared in the manifest may be created at process start (CR-11). |

## 8. Validation rules
There is no free-text input. The rules apply to content, configuration and build inputs; messages for users are short and plain.

| Field / input | Rule | Error message |
|---|---|---|
| `AdPlacement` values | Equal to the reviewed list (FR-14); `AdSlot` used only on listed screens | Developer: "Ad placement [VALUE] or screen [FILE] is not on the reviewed list (FEAT-025 FR-14)." |
| Ad request fields | Only the FR-22 allow-list | Developer: "Ad request carries [FIELD], which is not allowed (FEAT-025 FR-22)." |
| Ads folder imports | No import from crop, compression, export, preview, target, presets or pick code | Developer: "[FILE]:[LINE] lets ad code read feature data (FEAT-025 FR-22)." |
| Ad unit and app IDs | Release: real IDs from build config; debug and CI: vendor test IDs; never in docs | Developer: "Release build uses a test ad unit." or "Debug build uses a live ad unit (FEAT-025 FR-37)." |
| Entitlement value | One of `unknown`, `notAdFree`, `adFree`; anything else, or an error, becomes `unknown` | none (internal) |
| Consent state | One of `unknown`, `notRequired`, `required`, `obtained`, `refused` | none (internal) |
| Merged manifest | Within the widened allow-list (FR-23) | Existing FEAT-016 message with the permission name |
| Ads strings | Banned phrases (FEAT-016 FR-5), at most 20 words per sentence, present in six locales, no ICU placeholders | Developer: "Ads copy contains a banned claim or is missing in [LOCALE]." |
| Privacy policy link | https only; not a placeholder in a release build | Developer: "Privacy policy URL is missing (FEAT-025 FR-10)." |
| Options form unavailable | Show the neutral message | User: "This can't open right now. Try again later." |
| Ad-free row text | Fixed string | User: "Ads are removed on this phone." |

## 9. Edge cases & error states
| Case | Expected behaviour |
|---|---|
| Airplane mode at cold start, no stored consent | App starts normally; no form, no ad, no message; next cold start tries again |
| Airplane mode, stored consent "obtained" | Same as above; no ad can load, so nothing is collected; slot collapsed |
| Network returns mid-session | Next ad-eligible screen visit may request an ad (FR-18); no pop-in on a visit already shown |
| Consent refresh fails or times out | Treat as unknown; no ad request; silent |
| User travels from a non-regulated region to the EEA or UK | The CMP re-evaluates on a later refresh and asks if required (FR-5) [Hypothesis: CMP geography logic] |
| CMP cannot decide the region | Fail closed: no ad request |
| Form open when the screen rotates or the language changes | The form stays open; its language was fixed when it loaded [Hypothesis: the activity handles configuration changes, FEAT-016 section 5] |
| Back pressed on the form | Nothing happens: the vendor form stays until answered (CR-12) |
| App process killed while the form is open | Next start: status is unchanged; the form may show again per OQ-4 |
| Shared-in photo opens the app (cold start) | No form until the pick screen shows; photo flow uninterrupted (FR-3) |
| Entitlement `unknown` at start (first start after reinstall, restore pending) | No consent request, no ad; resolves when FEAT-026 reports |
| Entitlement flips to `adFree` while the form is open | The app cannot close the form; its result is ignored and no ad request is made (CR-6) |
| Entitlement flips to `adFree` while a banner shows | Banner removed within 1 s (FR-28) |
| Purchase refunded | Back to `notAdFree`; normal consent rules |
| User withdraws consent while a banner shows | Banner removed within 1 s (FR-8) |
| Ad fails, no fill (common on weak markets [Assumption]) | Slot stays collapsed; no retry storm (FR-17, FR-18) |
| Ad slow to load while the user already tapped Gallery | The load result is dropped; no view is attached to the next screen (FR-20) |
| Ad arrives while the user is typing or the keyboard is open | Not shown (FR-16) |
| Banner on a 360x640 screen at 200% font | The pick screen content scrolls above the slot; no control hidden behind the ad (NFR-4) |
| Ad tap opens a browser or store | App goes to the background; on return it shows the same screen; nothing about the user's photo is involved |
| Ad creative looks unsuitable (content, language) | Only vendor-console category and rating controls can act (OQ-6); no remote switch exists because there is no backend; a bad ad is fixed by a console change or an app update |
| SDK update adds a permission, provider or `queries` entry | The release gate fails and names it (FR-23); a person decides |
| SDK init throws or hangs | Caught; core flow unaffected; no retry loop (FR-29) |
| Device without Google Play services | Ads and consent stay silent; core flow unchanged (NFR-9) |
| Cyber café phone shared by customers | Consent is per device, not per person; the operator's choice applies to the next customer; the Ad choices row is reachable; the ad-free purchase is the way to remove ads |
| User clears app data or reinstalls | Consent resets and may be asked again (FR-5) |
| Data saver or restricted background data | Ads may not load; slot collapsed |
| Test build taps a live ad | Not allowed (FR-37); a CI check blocks live IDs in debug |
| Ads cut from R1 (roadmap cut order) | Ad-free state stays; FEAT-026 has nothing to remove and must be cut or redefined (section 11) |

## 10. Compliance & data privacy
- **Money / payments involved? PCI-DSS scope?** No. FEAT-025 handles no payment, card number, token or merchant credential. Ads show no checkout. The one-time purchase is store billing (FEAT-026); the stores keep the payment data [Assumption](docs/product/vision.md, Compliance scope). Ad revenue is paid by the ad network to the publisher's own account; that account and its payment details are never in the app or repo. So there is no PCI-DSS scope for the app. A user may still pick a photo of a card; ExactSize treats every image as opaque bytes and passes none to the SDK (FR-22) [Assumption: legal reading in OQ-15, FEAT-016 OQ-7].
- **Bangladesh Bank requirements that apply:** N/A for the app, reason: no payment instrument, wallet, payment service or money movement happens in the app, and no financial data is handled, so no Bangladesh Bank payment rule is engaged [Assumption](docs/product/vision.md, Compliance scope) [Hypothesis](docs/research/competitors.md, Market notes). No circular was checked. One flag outside the app: foreign-currency ad payouts to a publisher account in Bangladesh, and their tax treatment, are the publisher's finance matter; this PRD does not assess them (OQ-15). Revisit if the app ever takes payments itself.
- **Personal data collected, purpose, retention, consent:**
  - **By ExactSize itself:** none. FEAT-025 stores no consent record, age, identifier or ad history (FR-5, FR-11, FR-36).
  - **By the ad SDK and CMP, running inside the app (so "ExactSize never uploads your photos" is checkable for ExactSize's code, not provable for the SDK's internals [Hypothesis])**, typical categories for the Product Owner to replace with the pinned vendor's disclosure [PLACEHOLDER]:

| Data (Play Data safety category) | Typically collected by the SDK [Hypothesis] | Purpose | Notes |
|---|---|---|---|
| Device or other IDs: advertising ID | Yes, if AD_ID is declared and not reset by the user | Advertising, fraud prevention | Under OQ-1 option C it must not be used |
| IP address, approximate location derived from it | Yes, server-side | Ad delivery, region rules, fraud | The app requests no location permission (FR-6, FR-23) |
| App interactions (impressions, clicks) | Yes | Advertising, analytics for the vendor | Not visible to ExactSize in-app |
| App info and performance (diagnostics, crash data) | Possible | Vendor diagnostics | FEAT-016 OQ-7 platform crash question stays open |
| Device and OS details, app ID and version, language | Yes | Ad delivery | |
| Consent string and flags | Stored on the phone by the CMP | Proof and recall of the choice | No server copy by ExactSize (FR-5) |
| Photos, files, contacts, precise location, account data | No | n/a | Not requested, not passed (FR-22, FR-23) |

  - **Retention:** vendor's, per its disclosure [PLACEHOLDER]; the on-device consent state lasts until withdrawal, data clearing, uninstall or CMP expiry (the CMP expires consent after a set period [Hypothesis, verify]).
  - **Consent by region [Hypothesis, all to verify in the combined review, OQ-15]:** EEA, UK, Switzerland: opt-in consent through a TCF-based CMP (ePrivacy and GDPR); US states: notices or opt-out where the vendor CMP offers them, and COPPA for under-13; Brazil (LGPD), India (DPDP Act), Indonesia (PDP Law), Gulf states (PDPL) and others: consent or legal-basis rules differ and were not checked; Bangladesh: no specific data-protection law was checked. Default A treats every region the same on personalisation (none) and lets the CMP decide where a form is needed.
  - **Consent proof:** with no backend, the only record is the CMP's on-device state and whatever the vendor logs. Whether this meets a duty to demonstrate consent is unchecked [Hypothesis] (OQ-15).
- **Children (OQ-1, blocking).** Students are a target segment and some may be under 13 [Assumption](docs/product/vision.md, Compliance scope). Options: **A** general audience, non-personalised only, no age gate (recommended); **B** neutral age gate, stricter handling for under-13; **C** treat every user as child-directed (Families-style ads, no advertising ID, rating cap). Risks of A, each [Hypothesis] to verify: (1) Google Play may judge the audience as including children despite the declaration, and then require Families Policy handling, which could block a release; (2) COPPA applies on actual knowledge or child-directed content, and ExactSize collects no age, but the SDK collects identifiers; (3) India's DPDP Act is understood to restrict tracking and targeted advertising aimed at under-18s, and two of the competitors reviewed are India-regional apps [Fact](docs/research/competitors.md, landscape table), so Indian users are likely but unconfirmed [Hypothesis]; non-personalised ads may still involve device identifiers for frequency capping; (4) GDPR digital age of consent is 13 to 16 by member state. A is cheapest and fastest; C is lowest risk and lowest revenue; the trigger to move from A to C is a legal review that finds under-13 use is material or a Play audience finding.
- **Data safety label impact.** The "no data collected" claim is false for the ads build (register C7) and stays unused until the combined review (FEAT-016 OQ-7). The form must list the SDK's data types as collected and shared with a third party, taken from the pinned vendor's disclosure. Honest disclosure is a competitor gap worth keeping [Fact](docs/research/competitors.md, Gap 2). The store listing may say only what the register supports. iOS (ATT, App Store labels) is not part of R1.
- **Policy and store inputs [Hypothesis, verify against the current Google Play and ad network policies before release]:** ads declaration ("contains ads"); target audience and content; Data safety; advertising ID declaration where AD_ID is used; privacy policy URL in the listing and in the app (FR-10); Google's ad placement rules (no accidental-click layouts, no ads that mimic app controls, no ads on screens with sensitive content by our own rule FR-15); no tapping own live ads (FR-37); Families Policy only if option B or C is chosen.
- **Claims register changes (proposed; `claims.md` assigns final IDs through the FEAT-016 change procedure):**

| ID | Plain claim | Ads build | Check type |
|---|---|---|---|
| C1 | ExactSize never uploads your photos or signatures | True for ExactSize code; the SDK is not provable, so wording stays scoped | code test, manifest check |
| C5 | Logs hold only short status codes | "ExactSize's logs"; SDK logs excluded | code test |
| C6 | ExactSize has no permission to use the internet (internal only) | False | manifest check |
| C7 | ExactSize collects no data | False; use the vendor disclosure | manual checklist |
| C12 | ExactSize never gives ads your photos, file names or what you do in the app | True | static test (FR-22) plus capture |
| C13 | No ad is shown while your photo or signature is on screen | True | widget test (FR-14, FR-15) |
| C14 | The ads are not personalised (OQ-1 default A; wording must match the vendor's term) | True under A | config test (FR-11) plus vendor disclosure |
| C15 | You can change or withdraw your ad choice at any time | True | manual checklist (FR-7) |
| C16 | After the one-time purchase, ads and the ad SDK stay off | True once FEAT-026 ships | code test (FR-27) plus capture |

- **Privacy flags raised proactively:**
  1. **SDK in the same process:** the SDK has network access; the claim "ExactSize never uploads your photos" is checkable only for ExactSize code. Mitigations: no ad on photo screens, no data to the SDK, SDK start after consent, ad code in one folder, ad view released before the photo flow (FR-14 to FR-25).
  2. **Auto-start SDKs:** some SDKs start through manifest providers before any consent [Hypothesis]; FR-25 requires Stage 6 to prove otherwise or disable it.
  3. **Shared phones (cyber cafés):** consent and ads are per device, not per customer.
  4. **Co-visibility:** the target screen shows the chosen form, which reveals the application (FEAT-014 flag 1); a banner there adds accidental-tap risk beside inputs and the keyboard. This is a reason for the pick-screen-only default (OQ-3).
  5. **Contextual leakage:** the SDK must not receive or target on the chosen form, category, source or date (FEAT-014 flag 6) or any failure code or suggestion (FEAT-015); FR-22 covers this.
  6. **Installed-app and clipboard access** by an SDK are not provable from ExactSize code; the manifest gate rejects QUERY_ALL_PACKAGES, and Stage 6 reviews merged `queries` and any clipboard use [Hypothesis].
  7. **Backup:** consent and SDK data are excluded from backup (FEAT-016 FR-17); the cost is a re-ask after reinstall.
  8. **Vendor-managed text:** the consent form wording and language are the vendor's; ExactSize cannot guarantee it is short and plain in six languages (OQ-11).
  9. **No remote kill switch:** there is no backend; only vendor-console controls and app updates can react to a bad ad.
  10. **Nagging:** this feature adds no "remove ads" prompt; where the upgrade is offered is FEAT-026's decision.
- Sensitive values in examples use `[PLACEHOLDER]` (ad network name, app ID, ad unit IDs, policy URL). No real credential, ID or personal data appears in this document.

## 11. Dependencies
- **FEAT-016 (Implemented):** this feature changes what FEAT-016 promises. Changes needed there, not made by this PRD, each through the FEAT-016 change procedure and Product Owner approval: (1) widen the manifest allow-list (FR-8) and record it; (2) exempt the ads folder in the source scan (FR-9, its AC-6.3); (3) add reviewed-list entries (FR-10); (4) add the Ads part to the explainer, which is already at the 160-word cap [Fact](test/privacy/privacy_copy_test.dart), see OQ-14; (5) the "no placeholders" rule for explainer keys (FEAT-016 FR-6) must allow a literal vendor name; (6) FEAT-016 FR-15 forbids connectivity messages, and FR-9 here needs one neutral message (OQ-13); (7) FEAT-016 FR-4 says "no external link" in the ad-free build, and FR-10 here adds the policy link (FEAT-016 OQ-4 default already expects this); (8) claims C1, C5, C6, C7 and new claims. If option C is chosen, stripping AD_ID needs a recorded exception to FEAT-016 FR-8's "never strip with `tools:node="remove"`" rule.
- **FEAT-026:** provides the read-only entitlement (FR-26); its purchase and restore screens carry no ads (FR-15). Without FEAT-025, FEAT-026 has nothing to remove [Fact](docs/roadmap.md, FEAT-026 row).
- **FEAT-027:** may read `ConsentState` (FR-36); its roadmap row says "not in MVP" while Phase B lists it (conflict (c) below).
- **FEAT-001:** owns the pick screen layout where the slot and the privacy control live. **FEAT-005, FEAT-011, FEAT-014:** target and preset screens, no ad by default; their data never reaches the SDK. **FEAT-002, 004, 006, 007, 015, 008:** photo and failure screens, no ad (FR-15); memory matrices rerun (NFR-2). **FEAT-019:** strings and the translation workflow. **FEAT-020, 009, 012:** future screens default to no ad.
- **ADR-001, ADR-006, ADR-007:** Flutter, Riverpod, get_it; the ad SDK must not collide with the FileProvider authorities or the export bridges. Stage 6 likely needs a new ADR for the SDK and CMP choice (not numbered here).
- **Technology options for Stage 6, all [Hypothesis], none chosen:** a Flutter plugin for a major mobile ad network that bundles its own certified consent platform; or a separate Google-certified CMP plus an ad network SDK; the choice drives Data safety rows, the AD_ID question and iOS later.
- **UI:** the slot, the Ads section and the Ad choices row are real UI, so tell the Product Owner first and design with impeccable, lean, one pass [Fact](CLAUDE.md, Implementation, Budget). Non-visual work (interface, gates, strings, tests, checklist) may start earlier.
- **External and legal inputs:** publisher account with the ad network; CMP message and region setup in the vendor console; Play Console declarations; privacy policy text and URL [PLACEHOLDER]; the combined compliance review (OQ-15).
- **Conflicts and stale text found in other documents (proposals, not edited here):** (a) roadmap FEAT-025 row: "do not ship ads in the MVP", "ATT" and "MVP rises to 11.4 pw" are superseded by the 2026-11-18 merge and Android-first decisions; (b) roadmap MoSCoW says Should while the same row says consent becomes Must if ads ship, and the cut order may remove FEAT-025 while FEAT-026 depends on it; (c) roadmap FEAT-027 row says "not in MVP: no consent state" but Phase B lists FEAT-027 (0.5 pw) and the row depends on FEAT-025's consent state; (d) roadmap FEAT-016 row still says the label can say "no data collected" with a no-ads MVP; (e) FEAT-016 PRD shows OQ-2 and OQ-9 unticked although decisions.md records them as decided on 2026-11-26.

## 12. Open questions
Recommended defaults are written into the requirements above. The Product Owner decides.

- [x] **OQ-1 (blocking) Age and children.** **Decided 2026-12-04 (Product Owner): option A.** Options: **A** general audience (13+ declared), non-personalised ads only, no age gate, no age data; **B** neutral age gate, then child-directed handling for under-13 (extra screen, collects an age, +0.5 to 1.0 pw [Assumption], more store rules); **C** every user treated as child-directed (certified child-safe ad setup, no advertising ID, rating cap; lowest legal risk, lowest revenue [Hypothesis]). **Recommended default: A**, with the trigger to move to C stated in section 10. A alone does not remove the under-13 risk; the combined review (OQ-15) must read it. Revenue cost of non-personalised ads is unknown (no eCPM data).
- [ ] **OQ-2 (non-blocking) Consent scope.** Ask everyone in all regions, or let the CMP decide where a form is needed. **Recommended default:** CMP decides (FR-6); an everywhere-form adds a tap for users who need none.
- [ ] **OQ-3 (non-blocking) Ad formats and placement.** P1: one adaptive banner on the pick screen only. P2: banner on pick and target screens (more impressions, accidental-tap risk beside inputs and the keyboard). P3: P1 plus an interstitial after export on return to the pick screen (higher revenue, slows the under-30-second goal, ad complaints are a known issue in this category [Fact](docs/research/competitors.md, A2)). **Recommended default: P1**; widen only after real data. App-open and rewarded ads excluded.
- [ ] **OQ-4 (non-blocking) Consent timing and re-ask.** (a) Over the pick screen at first launch once it is interactive; (b) after the first completed export (no friction in the first session, but one-time users may never see an ad); (c) a short delay on first pick-screen visit. Re-ask after a dismissal: every cold start up to 3 times, then only through Ad choices [Assumption]. **Recommended default:** (a), re-ask limit 3. **1.1 (CR-2, pending D1):** no limit and no stored count; the form is asked again on a later cold start while the CMP reports consent required.
- [ ] **OQ-5 (non-blocking) Frequency and refresh.** **Recommended default:** one request per screen visit, no auto-refresh, at least 30 s apart (FR-18).
- [ ] **OQ-6 (non-blocking) Ad content controls.** General-audience content-rating cap and blocked categories (for example alcohol, gambling, dating, politics, religion) set in the vendor console, versus vendor defaults. **Recommended default:** cap plus blocks; the revenue cost is unknown. This is the only lever after release (no remote switch).
- [ ] **OQ-7 (non-blocking) Change or withdraw entry.** R1: row in the privacy explainer (3 taps). R2: also a small "Ad choices" link on the pick screen (1 tap, more clutter). Stricter reading of "withdrawing as easy as giving" favours R2 [Hypothesis]. **Recommended default: R1**, and the legal review may require R2.
- [ ] **OQ-8 (non-blocking) What is measurable.** Vendor console (revenue, fill, consent rate) and Play Console only; or local-only counters through FEAT-027; or opt-in analytics. **Recommended default:** vendor and Play consoles only; no in-app measurement (FR-36).
- [ ] **OQ-9 (non-blocking, Stage 6) SDK and CMP.** One ad network with its certified CMP and no mediation, versus a separate certified CMP. **Recommended default:** one network, one CMP, no mediation; decided in an ADR.
- [ ] **OQ-10 (non-blocking, before release) Privacy policy.** Who writes and hosts it (FEAT-016 OQ-4), whether to also bundle a readable copy in the app for offline use. **Recommended default:** hosted URL [PLACEHOLDER], link in the Ads section, no bundled copy.
- [ ] **OQ-11 (non-blocking) Vendor form languages.** The CMP form is vendor text. Accept it if it covers the six languages in the test (AC-9.3), else accept English fallback for a language and record it. **Recommended default:** accept and record; never claim review of vendor text.
- [ ] **OQ-12 (non-blocking) Effort and cut line.** Roadmap 2.0 pw. Earlier features grew 2 to 3 times at Stage 6. Draft estimate 2.5 to 3.5 pw [Assumption]: SDK and CMP with isolation 0.8, consent flow and entry 0.5, slot and entitlement hook 0.3, gates and lists 0.3, strings and explainer 0.3, register and checklist 0.3, test matrix with network capture 0.5 to 0.8, design pass 0.2. If FEAT-025 is cut, FEAT-026 must be cut or redefined. **Recommended default:** Stage 6 re-estimates; the Product Owner updates the roadmap.
- [ ] **OQ-13 (non-blocking) Offline message wording.** FEAT-016 FR-15 bans connectivity messages; FR-9 needs one. **Recommended default:** neutral wording that names no network, plus a FEAT-016 minor clarification.
- [ ] **OQ-14 (non-blocking) Explainer length.** The explainer is at its 160-word cap. **Recommended default:** the Ads part is a separate section with its own cap of 50 English words [Assumption]; FEAT-016 FR-3 and its section 3 metric get a minor change to say so.
- [ ] **OQ-15 (non-blocking for approval, blocking for release) Combined compliance review.** Extend FEAT-016 OQ-7 to cover: children (OQ-1), consent proof, regional laws (EU, UK, US states, India, Brazil, Indonesia, Gulf, Bangladesh), Data safety reading, advertising ID declaration, payout and tax treatment of ad revenue, and the PCI "opaque image" reading. **Recommended default:** one review using the register and inventory; ship no "no data collected" claim until done or the Product Owner records a waiver.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-04 | First draft |
| 1.0 | 2026-12-04 | Approved; OQ-1 decided: option A (general audience 13+, non-personalised only, no age gate); under-13 risk goes to the OQ-15 review before release |
| 1.1 | 2026-12-05 | Clarifications from the FEAT-025 Stage 7 spike (G0): CR-1 refusal read from TCF purpose 1 (FR-4); CR-2 re-ask on a later cold start with no stored count (FR-4; replaces the OQ-4 limit of 3); CR-3 policy link when no app can open it (FR-10, AC-4.4); CR-4 key `adsChoicesNotNeeded` (FR-35); CR-6 `adFree` while the form is open (section 9); CR-7 warm share-in under an open form (FR-3, AC-1.5); CR-8 non-personalised flag as `npa` extra (FR-22); CR-11 no initialise call and no traffic (FR-25, AC-5.1, NFR-12); CR-12 Back does not close the form (FR-4, AC-1.2, section 9); CR-13 no ad on an offline cold start (FR-2, flow D). CR-5 goes to the FEAT-026 PRD; CR-9 and CR-10 not triggered. Re-approved by the Product Owner 2026-12-05 |
| 1.2 | 2026-12-05 | Copy clarification (T21 review, Product Owner chose to fix the English first): FR-9 neutral message is now "This can't open right now. Try again later.", because the same message also covers the policy link (FR-10, CR-3); `adsChoicesNotNeeded` drops "here" (it read as "personalised elsewhere"; every request is non-personalised, CR-8). Re-approved by the Product Owner 2026-12-05 |
| 1.2 (note, no version change) | 2026-12-05 | FEAT-026 integration (FEAT-026-T05, D1; FEAT-026 PRD section 11): the explainer's Ads section gains one "Remove ads" row below Ad choices, shown while the entitlement is not `adFree`, opened through a callback so the ads folder imports nothing from `ad_free`; `AdsModule` registers FEAT-026's store entitlement instead of `AlwaysNotAdFree` in release, with the debug override `EXACTSIZE_ADS_ENTITLEMENT` kept. No change to FEAT-025's requirements, consent flow or fail-closed rule. Product Owner decision at FEAT-026 D1: change-log note only; FEAT-025 stays 1.2 Implemented |
