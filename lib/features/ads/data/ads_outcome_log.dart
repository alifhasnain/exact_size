/// Enum-only ad and consent log lines (FEAT-025 FR-30, tech section 4).
library;

import 'package:flutter/foundation.dart' show debugPrint;

enum AdsOutcome {
  entitlementUnknown('ENTITLEMENT_UNKNOWN'),
  adFree('AD_FREE'),
  consentRequired('CONSENT_REQUIRED'),
  consentNotRequired('CONSENT_NOT_REQUIRED'),
  consentObtained('CONSENT_OBTAINED'),
  consentRefused('CONSENT_REFUSED'),
  consentUpdateFailed('CONSENT_UPDATE_FAILED'),
  formShown('FORM_SHOWN'),
  formDismissed('FORM_DISMISSED'),
  formFailed('FORM_FAILED'),
  sdkReady('SDK_READY'),
  sdkFailed('SDK_FAILED'),
  loadOk('LOAD_OK'),
  loadFailed('LOAD_FAILED'),
  loadTimeout('LOAD_TIMEOUT'),
  idsInvalid('IDS_INVALID'),
  optionsFailed('OPTIONS_FAILED');

  const AdsOutcome(this.code);
  final String code;
}

/// Where log lines go; replaceable in tests. Own copy: the ads folder imports no other feature.
typedef AdsLogSink = void Function(String line);

void _debugPrintSink(String line) => debugPrint(line);

/// Every input is an enum, so a line holds no exception text, URL, error code or identifier.
class AdsOutcomeLog {
  const AdsOutcomeLog([this._sink = _debugPrintSink]);

  final AdsLogSink _sink;

  void log(AdsOutcome outcome) => _sink('exactsize.ads outcome=${outcome.code}');
}
