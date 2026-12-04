import 'dart:async';
import 'dart:io';

import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_ads_platform.dart';

void main() {
  test('every outcome line is enum-only (FR-30)', () {
    final lines = <String>[];
    final log = AdsOutcomeLog(lines.add);
    for (final o in AdsOutcome.values) {
      log.log(o);
    }
    expect(lines, hasLength(AdsOutcome.values.length));
    for (final l in lines) {
      expect(l, matches(RegExp(r'^exactsize\.ads outcome=[A-Z_]+$')));
    }
    expect(AdsOutcome.values.map((o) => o.code).toSet(), hasLength(AdsOutcome.values.length));
  });

  test('default entitlement is AlwaysNotAdFree; the override applies only outside release (FR-26, OQ-T4)', () {
    expect(entitlementFor(release: false, override: '').current, AdFreeState.notAdFree);
    expect(entitlementFor(release: false, override: 'adFree').current, AdFreeState.adFree);
    expect(entitlementFor(release: false, override: 'unknown').current, AdFreeState.unknown);
    expect(entitlementFor(release: false, override: 'nonsense'), isA<AlwaysNotAdFree>());
    expect(entitlementFor(release: true, override: 'adFree'), isA<AlwaysNotAdFree>());
    expect(entitlementFor(release: true, override: 'unknown'), isA<AlwaysNotAdFree>());
  });

  test('the DI module gives the default entitlement and is registered as AdFreeEntitlement', () {
    expect(_Module().adFreeEntitlement, isA<AlwaysNotAdFree>());
    final config = File('lib/di/injection.config.dart').readAsStringSync();
    expect(config, contains('AdFreeEntitlement>('), reason: 'run build_runner after changing AdsModule');
  });

  test('guarded returns the failure value for a throwing or hanging call, never throws (FR-29)', () async {
    expect(await guarded(() async => throw StateError('x'), SdkInit.failed), SdkInit.failed);
    expect(await guarded<SdkInit>(() => throw StateError('sync'), SdkInit.failed), SdkInit.failed);
    final sw = Stopwatch()..start();
    final hung = await guarded(() => Completer<SdkInit>().future, SdkInit.failed, timeout: const Duration(milliseconds: 50));
    expect(hung, SdkInit.failed);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
    expect(await guarded(() async => SdkInit.ready, SdkInit.failed), SdkInit.ready);
  });

  test('fake platform records calls', () async {
    final p = FakeAdsPlatform();
    await p.refreshConsent();
    await p.initialize();
    expect(p.calls, ['refreshConsent', 'initialize']);
  });
}

class _Module extends AdsModule {}
