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

  test('release uses the store entitlement; a debug override applies only outside release (FR-26, OQ-T4; FEAT-026-T08)', () {
    const store = FixedAdFree(AdFreeState.adFree);
    expect(entitlementFor(release: true, override: '', store: store), same(store));
    expect(entitlementFor(release: true, override: 'notAdFree', store: store), same(store));
    expect(entitlementFor(release: true, override: 'unknown', store: store), same(store));
    expect(entitlementFor(release: false, override: '', store: store), same(store), reason: 'debug without override: store (OQ-T3)');
    expect(entitlementFor(release: false, override: 'nonsense', store: store), same(store));
    expect(entitlementFor(release: false, override: 'notAdFree', store: store).current, AdFreeState.notAdFree);
    expect(entitlementFor(release: false, override: 'unknown', store: store).current, AdFreeState.unknown);
  });

  test('the DI module passes the named store entitlement through and is registered as AdFreeEntitlement', () {
    const store = FixedAdFree(AdFreeState.adFree);
    expect(_Module().adFreeEntitlement(store), same(store));
    final config = File('lib/di/injection.config.dart').readAsStringSync();
    expect(config, contains("instanceName: 'store'"), reason: 'run build_runner after changing the modules');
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
