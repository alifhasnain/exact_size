/// Enum-only ad-free log lines (FEAT-026 FR-23): no token, order ID, price, account or error text.
library;

import 'package:flutter/foundation.dart' show debugPrint;

enum AdFreeOutcome {
  cacheAdFree('CACHE_AD_FREE'),
  cacheNotAdFree('CACHE_NOT_AD_FREE'),
  cacheNone('CACHE_NONE'),
  cacheWriteFailed('CACHE_WRITE_FAILED'),
  verifiedAdFree('VERIFIED_AD_FREE'),
  verifiedNotAdFree('VERIFIED_NOT_AD_FREE'),
  verifiedPending('VERIFIED_PENDING'),
  noAnswer('NO_ANSWER'),
  boundReached('BOUND_REACHED'),
  billingUnavailable('BILLING_UNAVAILABLE'),
  purchased('PURCHASED'),
  purchasePending('PURCHASE_PENDING'),
  purchaseCancelled('PURCHASE_CANCELLED'),
  purchaseFailed('PURCHASE_FAILED'),
  alreadyOwned('ALREADY_OWNED');

  const AdFreeOutcome(this.code);
  final String code;
}

typedef AdFreeLogSink = void Function(String line);

void _debugPrintSink(String line) => debugPrint(line);

class AdFreeLog {
  const AdFreeLog([this._sink = _debugPrintSink]);

  final AdFreeLogSink _sink;

  void log(AdFreeOutcome outcome) => _sink('exactsize.adfree outcome=${outcome.code}');
}
