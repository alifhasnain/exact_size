/// Flow A: the one rule for requesting an ad (FEAT-025 FR-1, FR-14, FR-17, FR-18, FR-27, FR-37).
library;

import 'ad_free.dart';
import 'consent_state.dart';

/// True only when every input allows a request. There is no "online" input:
/// an offline load fails fast and the slot stays collapsed (FR-17, FEAT-016 FR-15).
bool mayRequestAd({
  required AdFreeState entitlement,
  required ConsentState consent,
  required bool sdkReady,
  required bool placementActive,
  required bool cooledDown,
  required bool idsValid,
}) =>
    entitlement == AdFreeState.notAdFree &&
    consent.allowsAds &&
    sdkReady &&
    placementActive &&
    cooledDown &&
    idsValid;
