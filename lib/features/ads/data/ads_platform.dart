/// The only seam to the ad SDK and consent platform (FEAT-025 tech section 3, ADR-008).
/// Every method returns a value and never throws; each call is bounded by [adsCallTimeout]
/// (FR-29). Tests use a fake. The banner load joins this seam with the slot (FEAT-025-T16).
library;

import 'dart:async';

/// FR-29: no ad or consent call may hang the app [Assumption: 10 s].
const adsCallTimeout = Duration(seconds: 10);

/// What the CMP reports (UMP has exactly these four, FEAT-025-T01 V4).
enum CmpStatus { unknown, required, notRequired, obtained }

enum ConsentUpdate { ok, failed }

/// `notNeeded`: no form was required; `shown`: the user answered it; `failed`: it could not load.
enum FormResult { shown, notNeeded, failed }

enum SdkInit { ready, failed }

abstract interface class AdsPlatform {
  /// Refreshes the CMP status once (FR-2). Before it returns, [consentStatus] is `unknown`.
  Future<ConsentUpdate> refreshConsent();

  Future<CmpStatus> consentStatus();

  /// True when TCF applies and purpose 1 is not granted, or the signal is missing or unreadable
  /// (FR-4, CR-1: fail closed).
  Future<bool> purpose1Refused();

  Future<FormResult> showConsentFormIfRequired();

  Future<bool> privacyOptionsRequired();

  Future<FormResult> showPrivacyOptions();

  /// Starts the ad SDK; called once, only after consent allows ads (FR-25).
  Future<SdkInit> initialize();
}

/// Runs [call] and returns [onFailure] if it throws or takes longer than [timeout] (FR-29).
/// A null [timeout] is only for a vendor form waiting on the user's answer, which is not a hang.
/// The error itself is dropped: no exception text is kept or logged (FR-30).
Future<T> guarded<T>(Future<T> Function() call, T onFailure, {Duration? timeout = adsCallTimeout}) async {
  try {
    final f = Future<T>.sync(call);
    return await (timeout == null ? f : f.timeout(timeout));
  } catch (_) {
    return onFailure;
  }
}
