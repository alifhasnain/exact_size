import 'dart:convert';

import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-026-T02 (FR-3, FR-5, tech section 5): the cache record.
void main() {
  final at = DateTime.utc(2026, 12, 5, 10);
  final ms = at.millisecondsSinceEpoch;

  test('valid v: 1 records parse for both states; extra fields are ignored', () {
    final a = AdFreeRecord.parse('{"v":1,"state":"adFree","verifiedAt":$ms}')!;
    expect((a.state, a.verifiedAt), (AdFreeState.adFree, at));
    expect(AdFreeRecord.parse('{"v":1,"state":"notAdFree","verifiedAt":$ms,"x":true}')!.state, AdFreeState.notAdFree);
  });

  test('anything else is no cache, without throwing', () {
    for (final text in [
      '',
      'not json',
      '[]',
      '{"v":1,"state":"adFree",',
      '{"v":2,"state":"adFree","verifiedAt":$ms}',
      '{"state":"adFree","verifiedAt":$ms}',
      '{"v":1,"state":"unknown","verifiedAt":$ms}',
      '{"v":1,"state":"premium","verifiedAt":$ms}',
      '{"v":1,"state":"adFree"}',
      '{"v":1,"state":"adFree","verifiedAt":"$ms"}',
    ]) {
      expect(AdFreeRecord.parse(text), isNull, reason: text);
    }
  });

  test('encode writes exactly v, state and verifiedAt, and round-trips', () {
    final r = AdFreeRecord(AdFreeState.adFree, at);
    expect(jsonDecode(r.encode()), {'v': 1, 'state': 'adFree', 'verifiedAt': ms});
    final back = AdFreeRecord.parse(r.encode())!;
    expect((back.state, back.verifiedAt), (r.state, r.verifiedAt));
  });

  test('staleness: 23 h fresh, 25 h stale, a future time valid but stale', () {
    final r = AdFreeRecord(AdFreeState.notAdFree, at);
    expect(r.isStale(at.add(const Duration(hours: 23))), isFalse);
    expect(r.isStale(at.add(const Duration(hours: 25))), isTrue);
    final future = AdFreeRecord.parse('{"v":1,"state":"adFree","verifiedAt":${ms + 3600000}}')!;
    expect(future.state, AdFreeState.adFree);
    expect(future.isStale(at), isTrue);
  });
}
