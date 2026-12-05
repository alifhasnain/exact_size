/// The local ad-free cache record (FEAT-026 tech section 5): exactly `v`, `state`, `verifiedAt`.
library;

import 'dart:convert';

import 'package:exact_size/features/ads/domain/ad_free.dart';

class AdFreeRecord {
  const AdFreeRecord(this.state, this.verifiedAt);

  static const version = 1;

  /// Re-check with Play on resume once the last answer is older than this (FR-9b).
  static const staleAfter = Duration(hours: 24);

  /// Only [AdFreeState.adFree] or [AdFreeState.notAdFree]; `unknown` is never stored.
  final AdFreeState state;
  final DateTime verifiedAt;

  /// Anything other than a valid `v: 1` record is no cache, silently (FR-3, FR-5).
  static AdFreeRecord? parse(String text) {
    try {
      final json = jsonDecode(text);
      if (json is! Map<String, Object?> || json['v'] != version) return null;
      final state = switch (json['state']) {
        'adFree' => AdFreeState.adFree,
        'notAdFree' => AdFreeState.notAdFree,
        _ => null,
      };
      final at = json['verifiedAt'];
      if (state == null || at is! int) return null;
      return AdFreeRecord(state, DateTime.fromMillisecondsSinceEpoch(at, isUtc: true));
    } on FormatException {
      return null;
    }
  }

  String encode() {
    assert(state != AdFreeState.unknown, 'unknown is never cached');
    return jsonEncode({'v': version, 'state': state.name, 'verifiedAt': verifiedAt.millisecondsSinceEpoch});
  }

  /// A future [verifiedAt] (clock changed) is stale, so Play is asked again (PRD section 8).
  bool isStale(DateTime now) => verifiedAt.isAfter(now) || now.difference(verifiedAt) > staleAfter;
}
