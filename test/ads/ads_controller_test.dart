import 'dart:async';

import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/domain/consent_state.dart';
import 'package:exact_size/features/ads/presentation/ads_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_ads_platform.dart';

class _Switchable implements AdFreeEntitlement {
  _Switchable(this.current);
  @override
  AdFreeState current;
  final _c = StreamController<AdFreeState>.broadcast();
  @override
  Stream<AdFreeState> get changes => _c.stream;
  void set(AdFreeState s) {
    current = s;
    _c.add(s);
  }

  void fail() => _c.addError(StateError('x'));
}

class _HangingPlatform extends FakeAdsPlatform {
  @override
  Future<ConsentUpdate> refreshConsent() => Completer<ConsentUpdate>().future;
  @override
  Future<CmpStatus> consentStatus() => throw StateError('boom');
}

({ProviderContainer c, List<String> log}) _setup(AdsPlatform p, AdFreeEntitlement e) {
  final log = <String>[];
  final c = ProviderContainer(overrides: [
    adsPlatformProvider.overrideWithValue(p),
    adFreeEntitlementProvider.overrideWithValue(e),
    adsLogProvider.overrideWithValue(AdsOutcomeLog(log.add)),
    adsTimeoutProvider.overrideWithValue(const Duration(milliseconds: 50)),
  ]);
  addTearDown(c.dispose);
  return (c: c, log: log);
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  test('notAdFree: refresh, status, then initialise once (FR-1, FR-2, FR-25)', () async {
    final p = FakeAdsPlatform(status: CmpStatus.notRequired);
    final s = _setup(p, const AlwaysNotAdFree());
    final ctl = s.c.read(adsControllerProvider.notifier);
    await ctl.start();
    await ctl.start(); // a rebuild or second call does nothing
    expect(p.calls, ['refreshConsent', 'consentStatus', 'initialize']);
    final st = s.c.read(adsControllerProvider);
    expect((st.consent, st.sdkReady), (ConsentState.notRequired, true));
    expect(s.c.read(consentStateProvider), ConsentState.notRequired);
    expect(s.log, ['exactsize.ads outcome=CONSENT_NOT_REQUIRED', 'exactsize.ads outcome=SDK_READY']);
  });

  test('refused purpose 1 and required consent never initialise (FR-4, CR-1)', () async {
    for (final (status, refused, want) in [
      (CmpStatus.obtained, true, ConsentState.refused),
      (CmpStatus.required, false, ConsentState.required),
      (CmpStatus.unknown, false, ConsentState.unknown),
    ]) {
      final p = FakeAdsPlatform(status: status, refused: refused);
      final s = _setup(p, const AlwaysNotAdFree());
      await s.c.read(adsControllerProvider.notifier).start();
      expect(p.calls, isNot(contains('initialize')), reason: '$status');
      expect(s.c.read(adsControllerProvider).consent, want);
      expect(s.c.read(adsControllerProvider).sdkReady, isFalse);
    }
  });

  test('unknown and adFree make zero platform calls (FR-27, NFR-12)', () async {
    for (final e in [AdFreeState.unknown, AdFreeState.adFree]) {
      final p = FakeAdsPlatform();
      final s = _setup(p, FixedAdFree(e));
      await s.c.read(adsControllerProvider.notifier).start();
      expect(p.calls, isEmpty, reason: '$e');
      expect(s.c.read(adsControllerProvider).entitlement, e);
    }
  });

  test('a stream error becomes unknown; adFree mid-session stops; refund applies normal rules (FR-28)', () async {
    final e = _Switchable(AdFreeState.unknown);
    final p = FakeAdsPlatform(status: CmpStatus.obtained);
    final s = _setup(p, e);
    await s.c.read(adsControllerProvider.notifier).start();
    expect(p.calls, isEmpty);

    e.set(AdFreeState.notAdFree); // FEAT-026 resolves (or a refund)
    await _settle();
    expect(p.calls, ['refreshConsent', 'consentStatus', 'purpose1Refused', 'initialize']);
    expect(s.c.read(adsControllerProvider).sdkReady, isTrue);

    e.set(AdFreeState.adFree); // purchase mid-session: no further platform call
    await _settle();
    expect(s.c.read(adsControllerProvider).entitlement, AdFreeState.adFree);
    expect(p.calls, hasLength(4));

    e.fail();
    await _settle();
    expect(s.c.read(adsControllerProvider).entitlement, AdFreeState.unknown);

    e.set(AdFreeState.notAdFree);
    await _settle();
    expect(p.calls.where((c) => c == 'refreshConsent'), hasLength(1), reason: 'refresh once per process');
    expect(p.calls.where((c) => c == 'initialize'), hasLength(1), reason: 'initialise once per process');
  });

  test('a hanging or throwing platform leaves a safe status and logs enums only (FR-29, FR-30)', () async {
    final s = _setup(_HangingPlatform(), const AlwaysNotAdFree());
    await s.c.read(adsControllerProvider.notifier).start();
    final st = s.c.read(adsControllerProvider);
    expect((st.consent, st.sdkReady), (ConsentState.unknown, false));
    expect(s.log, ['exactsize.ads outcome=CONSENT_UPDATE_FAILED']);
    for (final l in s.log) {
      expect(l, matches(RegExp(r'^exactsize\.ads outcome=[A-Z_]+$')));
    }
  });
}
