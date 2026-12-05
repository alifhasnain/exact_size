---
id: PLAY-SETUP
title: Google Play Console set-up guide for ExactSize (Product Owner)
status: Proposed
version: 0.1
updated: 2026-12-05
links: [FEAT-026, FEAT-026-TASKS, FEAT-025, FEAT-016-CLAIMS, PRIVACY-POLICY]
---

# Google Play Console set-up for ExactSize

This guide is for you, the Product Owner. It walks through everything Google Play needs before ExactSize can be tested with real purchases and then released. Claude cannot do these steps for you: they need your Google account, your passwords, your identity and your bank details, and project rules forbid Claude from entering any of them.

**Short answer to "can we skip this for now?": yes.** Nothing here blocks the work that is left except three FEAT-026 tasks (see section 12). Do it whenever you are ready; the steps that take the longest are marked ⏱ so you can start those early.

Google changes Play Console menus often. The menu paths below were checked against Google's help pages on 2026-12-05; if a name differs on your screen, search the Play Console help for the section title.

---

## 1. What you need before you start

| Item | Why | Notes |
|---|---|---|
| A Google account you will keep for years | Owns the developer account and the app | Not a shared or throwaway account |
| Government ID | Google verifies the account holder | Personal or organisation account, see section 2 |
| A bank account in Bangladesh | Payouts for the ad-free purchase | Google pays Bangladeshi merchants in US dollars by wire transfer [Fact](https://support.google.com/googleplay/android-developer/answer/9306917) |
| The registration fee | One-time fee to open a developer account | Paid by card in Play Console |
| The privacy policy page live at `https://www.trinomiallabs.com/exact-size-privacy-policy` | Play requires it because the app shows ads and sells a purchase | Text is ready in `docs/legal/privacy-policy.md`; fill its `[PLACEHOLDER]`s first |
| A Windows PC with Android Studio's JDK (already installed) | To create the upload key (section 6) | — |

---

## 2. Create the developer account ⏱

1. Go to the Google Play Console sign-up page and sign in with the Google account from section 1.
2. Choose the **account type**:

| | Personal | Organisation |
|---|---|---|
| Who | You as an individual | A registered company (for example Trinomial Labs, if it is registered) |
| Extra documents | ID | ID plus a **D-U-N-S number** for the company |
| Testing rule before you can publish | **12 testers in a closed test for 14 days in a row** (accounts created after 13 Nov 2023) [Fact](https://support.google.com/googleplay/android-developer/answer/14151465) | No such rule |
| Name shown on the store | Your legal name | The company name |

   **Recommendation:** if Trinomial Labs is a registered company, use an **organisation** account. It skips the 12-tester rule and shows the company name, which matches the privacy policy. If it is not registered, a personal account works but plan section 11 early.
3. Pay the fee, complete identity verification and wait for approval (often a few days).

---

## 3. Payments profile (needed to sell "Remove ads")

You need this before the in-app product can be bought, even by testers.

1. In Play Console: **Settings (gear) → Payments profile** (newer consoles: *Manage account → Play apps settings → Monetization settings*). Create the profile with your legal name or business name, legal address (no PO box), contact and support email [Fact](https://support.google.com/googleplay/android-developer/answer/7161426).
2. **Careful: a payments profile can be linked to a Play Console only once and cannot be changed later** [Fact](https://support.google.com/googleplay/android-developer/answer/3092739). Use the same legal entity as the developer account.
3. Under **How you get paid**, add the Bangladeshi bank account and verify it. Bangladesh supports merchant registration [Fact](https://support.google.com/googleplay/android-developer/answer/9306917).
4. Tax: for purchases by customers in Bangladesh, Google calculates and pays the VAT [Fact](https://support.google.com/googleplay/android-developer/answer/138000). Ask an accountant about your own income tax.

---

## 4. Create the app

**Home → Create app**, then:

| Field | Choose | Why |
|---|---|---|
| App name | **ExactSize** (up to 30 characters; you may add a short tag, for example "ExactSize: Photo Resizer") | The store name, not the package name |
| Default language | **English (United Kingdom) – en-GB** | The app's English uses British spelling ("personalised") |
| App or game | **App** | — |
| Free or paid | **Free** | The app is free with ads; "Remove ads" is an in-app purchase. **A free app can never become paid later**, which is fine here |
| Declarations | Tick that the app follows the Developer Program Policies and US export laws | Required |

The package name is fixed by the first upload and can never change: it will be `com.trinomiallabs.exactsize` (already set in the code).

---

## 5. Store settings and listing

### 5.1 Category and tags
**Grow users → Store presence → Store settings → App category** [Fact](https://support.google.com/googleplay/android-developer/answer/9859673):

- **Application type:** App
- **Category: Photography** (recommended). Google defines it as "cameras, photo editing tools, photo management, and sharing", and ExactSize is a photo resizing and compression tool, so people searching for photo resizers look there.
  - Alternative: **Tools** ("tools for Android devices"). Choose it only if you want to sit next to file and phone utilities; it fits less well.
  - Not **Productivity** (Google lists notepads, calendars, calculators and similar).
- **Tags:** up to 5, picked from Google's list. Choose the most obviously relevant ones offered for photo editing or resizing; skip anything about cameras, social media or AI.
- **Contact details:** a support email you read (it is public on the store page), and the website `https://www.trinomiallabs.com`.

### 5.2 Main store listing
**Grow users → Store presence → Main store listing:**

- Short description (80 characters) and full description (4,000 characters). Claude can draft both in all six languages later; they must not claim more than the privacy claims register allows (no "no data collected", no "100% private", no "secure"; see `docs/features/FEAT-016-on-device-privacy/claims.md`).
- App icon 512×512 PNG, feature graphic 1024×500, at least 2 phone screenshots. Use synthetic photos only, never a real person's photo or signature.

---

## 6. Upload key (E1) ⏱

Google Play re-signs the app with its own key (**Play App Signing**, on by default for new apps). You only make an **upload key**, which proves that uploads come from you.

1. Open PowerShell. Make a folder for the key, **outside** the project folder:

```powershell
New-Item -ItemType Directory -Force "$env:USERPROFILE\keys"
```

   Then create the key:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore "$env:USERPROFILE\keys\exactsize-upload.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

2. keytool asks for a password and your name or organisation. **Type the password only into keytool, never into the chat with Claude.**
3. **Back up** the `.jks` file and the password in two safe places (for example a password manager and an offline USB drive). If you lose them you can ask Google to reset the upload key, but it takes time.
4. Then tell Claude: "the upload key exists". Claude will wire the release build to read it from a git-ignored `android/key.properties` file that **you** fill in with the path and passwords (Claude writes only a template with `[PLACEHOLDER]` values). This is a small change Claude proposes first, because the tech plan did not include it (FEAT-026 tasks, Open item 1).

---

## 7. Internal test track (E2)

The fastest track: up to 100 testers, available within minutes, no review wait for most updates.

1. Claude builds the signed bundle once section 6 is wired: `flutter build appbundle --release` (with the ads IDs file), giving `build/app/outputs/bundle/release/app-release.aab`.
2. **Test and release → Testing → Internal testing → Create new release.** Upload the `.aab`, add release notes ("Internal test"), save, review and roll out.
3. **Testers tab:** create an email list with your own Gmail account (and anyone else helping). Copy the **opt-in link**, open it on your phone while signed in with that account, accept, then install ExactSize from the Play Store link it shows.

Play will ask you to finish the **App content** section (section 9) before or during the first release. You can do the internal test first and the rest later, but everything in section 9 must be done before the public release.

---

## 8. The "Remove ads" product (E3)

**Monetize with Play → Products → One-time products → Create one-time product** [Fact](https://support.google.com/googleplay/android-developer/answer/16430488):

| Field | Value |
|---|---|
| Product ID | **`remove_ads`** (suggested). Lower case, digits, `_` and `.` only. **It can never be changed or reused**, so decide once and tell Claude: it goes into the app code |
| Name | Remove ads |
| Description | Removes ads from ExactSize on every phone signed in to your Google account. Ad removal only. |
| Tax and compliance | Defaults (digital content) |
| Purchase option | Type **Buy** (not Rent) |
| Price | Your price (OQ-2). A temporary price is fine for testing; you can change it before release. Set one price and let Play convert it for other countries, then adjust Bangladesh if you want a round number |
| Status | **Activate** the purchase option. A draft option is invisible to the app [Fact](https://support.google.com/googleplay/android-developer/answer/16430488) |

Rules from the PRD: the name and description promise **ad removal only** (FR-30). It is one product, bought once, never consumed.

---

## 9. App content (Policy → App content)

Answer these from the app as it is. Claude's references are in brackets.

| Section | Answer |
|---|---|
| Privacy policy | `https://www.trinomiallabs.com/exact-size-privacy-policy` (must be live and match `docs/legal/privacy-policy.md`) |
| App access | All functionality is available without special access (no login) |
| Ads | **Yes, my app contains ads** |
| Content rating | Fill the questionnaire: category **Utility, Productivity, Communication, or Other**; answer **No** to violence, sexuality, language, drugs, gambling and user-to-user interaction; **Yes** to "contains ads" if asked; digital purchases: yes. Expected result: the lowest age rating in each region |
| Target audience and content | Ages **13–15, 16–17 and 18+** only. **Do not tick any under-13 group** (FEAT-025 OQ-1 decision A: general audience 13+, non-personalised ads) |
| Advertising ID | **Yes**, the app uses the advertising ID, for **Advertising or marketing** (the Google ad SDK declares it) |
| Data safety | Copy from section 2 of `claims.md`, after checking each Google SDK row against Google's current disclosure (release checklist). Never answer "no data collected": the ad SDK collects device and app data. Purchase history: the Google Play billing purchase is handled by Google |
| Government app, financial features, health, news | No / None |

---

## 10. Licence testers (E4) and test purchases (E7)

1. **Settings → License testing** (newer consoles: *Manage account → Play apps settings → Monetization settings → License testing*) [Fact](https://support.google.com/googleplay/android-developer/answer/6062777). Add the same Gmail accounts as the internal test list. Your own developer account always counts as a tester.
2. Licence testers buy with **test cards** and are **not charged**. Without this list, internal testers pay real money [Fact](https://support.google.com/googleplay/android-developer/answer/6062777).
3. On the purchase sheet, choose a test instrument: "Test card, always approves" (normal purchase), or a "slow" test card (to test **pending**, if offered).
4. To test a refund (E7): **Order management**, find the test order, **Refund** (and tick "remove entitlement" if offered). ExactSize should show ads again after its next check.

---

## 11. Closed test before production (personal accounts only) ⏱

If you chose a personal account in section 2, Google keeps the **Production** button locked until you run a **closed test with at least 12 testers who stay opted in for 14 days in a row**, then apply for production access; review usually takes up to 7 days [Fact](https://support.google.com/googleplay/android-developer/answer/14151465).

- Recruit more than 12 (for example 15–20) in case some drop out.
- Testers must open and use the app, not just install it.
- The internal test (section 7) does **not** count; it must be **Testing → Closed testing**.

This is the longest step, so start it as soon as the first signed build exists.

---

## 12. What can wait, and what it blocks

| Step | Blocks | Can the rest go on? |
|---|---|---|
| Developer account, payments profile (2, 3) | Everything in Play | Yes |
| Upload key (6, E1) | Signed builds: T09, T17 | Yes |
| Internal test track (7, E2) | Real Play answers: T09, T17 | Yes |
| "Remove ads" product (8, E3) | Real purchases and the product ID in code: T09, T17 | Yes |
| Licence testers (10, E4) and refunds (E7) | Free test purchases and the refund check: T09, T17 | Yes |
| App content, Data safety, policy page live (9) | Public release (release checklist) | Yes |
| Closed test, personal accounts (11) | Public release | Yes |
| Price (OQ-2, E5) | Public release only | Yes |

**FEAT-026 tasks that can go on now without any of this:** T16 (translations, you run `/l10n-translate` per language), T18 (claims register), T19 (privacy policy section 5), T20 (release checklist rows). **Tasks that wait:** T09 (checks against real Google Play), T17 (real-phone purchase test record) and T21 (final CI and G-final), so FEAT-026 cannot be marked Implemented until you have done sections 2, 3, 6, 7, 8 and 10.

---

## 13. When you are back

Tell Claude which of these are done. Claude then:

1. proposes and wires the release signing (section 6, step 4);
2. sets the product ID in `lib/features/ad_free/data/play_billing_gateway.dart`;
3. builds the bundle for you to upload (section 7);
4. runs T09 and T17 on your phone with your tester account, asking before any phone setting change (signing out of Play, switching accounts, airplane mode).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-05 | First version (FEAT-026, after G2) |
