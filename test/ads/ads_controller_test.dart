import 'dart:async';

import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/domain/ad_placement.dart';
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

/// Holds one platform call open until [gate] completes (CI app_start: the provider is disposed meanwhile).
class _GatedPlatform extends FakeAdsPlatform {
  _GatedPlatform(this.step) : super(status: CmpStatus.obtained);
  final String step;
  final gate = Completer<void>();
  Future<T> _hold<T>(String name, Future<T> Function() call) async {
    if (name == step) await gate.future;
    return call();
  }

  @override
  Future<ConsentUpdate> refreshConsent() => _hold('refreshConsent', super.refreshConsent);
  @override
  Future<CmpStatus> consentStatus() => _hold('consentStatus', super.consentStatus);
  @override
  Future<bool> purpose1Refused() => _hold('purpose1Refused', super.purpose1Refused);
  @override
  Future<bool> privacyOptionsRequired() => _hold('privacyOptionsRequired', super.privacyOptionsRequired);
}

({ProviderContainer c, List<String> log}) _setup(AdsPlatform p, AdFreeEntitlement e, {DateTime Function()? clock}) {
  final log = <String>[];
  final c = ProviderContainer(
    overrides: [
      adsPlatformProvider.overrideWithValue(p),
      adFreeEntitlementProvider.overrideWithValue(e),
      adsLogProvider.overrideWithValue(AdsOutcomeLog(log.add)),
      adsTimeoutProvider.overrideWithValue(const Duration(milliseconds: 50)),
      adsSettleProvider.overrideWithValue(const Duration(milliseconds: 40)),
      if (clock != null) adsClockProvider.overrideWithValue(clock),
    ],
  );
  addTearDown(c.dispose);
  return (c: c, log: log);
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  test('disposed while a platform call is pending: start() ends quietly (CI app_start)', () async {
    for (final step in ['refreshConsent', 'consentStatus', 'purpose1Refused', 'privacyOptionsRequired']) {
      final p = _GatedPlatform(step);
      final c = ProviderContainer(
        overrides: [
          adsPlatformProvider.overrideWithValue(p),
          adFreeEntitlementProvider.overrideWithValue(const AlwaysNotAdFree()),
          adsLogProvider.overrideWithValue(AdsOutcomeLog((_) {})),
        ],
      );
      final started = c.read(adsControllerProvider.notifier).start();
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      p.gate.complete();
      await expectLater(started, completes, reason: step);
      expect(p.calls, isNot(contains('initialize')), reason: step);
    }
  });

  test('notAdFree: refresh, status, then initialise once (FR-1, FR-2, FR-25)', () async {
    final p = FakeAdsPlatform(status: CmpStatus.notRequired);
    final s = _setup(p, const AlwaysNotAdFree());
    final ctl = s.c.read(adsControllerProvider.notifier);
    await ctl.start();
    await ctl.start(); // a rebuild or second call does nothing
    expect(p.calls, ['refreshConsent', 'consentStatus', 'privacyOptionsRequired', 'initialize']);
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
    expect(p.calls, ['refreshConsent', 'consentStatus', 'purpose1Refused', 'privacyOptionsRequired', 'initialize']);
    expect(s.c.read(adsControllerProvider).sdkReady, isTrue);

    e.set(AdFreeState.adFree); // purchase mid-session: no further platform call
    await _settle();
    expect(s.c.read(adsControllerProvider).entitlement, AdFreeState.adFree);
    expect(p.calls, hasLength(5));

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

  group('FEAT-025-T12 form timing, Ad choices and cool-down', () {
    Future<(FakeAdsPlatform, ({ProviderContainer c, List<String> log}))> required0() async {
      final p = FakeAdsPlatform(status: CmpStatus.required, form: FormResult.shown);
      final s = _setup(p, const AlwaysNotAdFree());
      await s.c.read(adsControllerProvider.notifier).start();
      p.calls.clear();
      return (p, s);
    }

    test('no form while inactive, after going inactive, or before the settle time (FR-3)', () async {
      final (p, s) = await required0();
      final ctl = s.c.read(adsControllerProvider.notifier);
      await _settle();
      expect(p.calls, isEmpty, reason: 'never active');
      ctl.placementActive(true);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      ctl.placementActive(false); // pushed or opening before the settle time
      await _settle();
      expect(p.calls, isEmpty);
      ctl.placementActive(true);
      await _settle();
      expect(p.calls.first, 'showConsentFormIfRequired');
    });

    test('settled before the first consent status: the form opens once the status says required (G2 phone)', () async {
      final p = FakeAdsPlatform(status: CmpStatus.required, form: FormResult.shown);
      final s = _setup(p, const AlwaysNotAdFree());
      final ctl = s.c.read(adsControllerProvider.notifier);
      ctl.placementActive(true);
      await _settle(); // settled while consent is still unknown
      expect(p.calls, isEmpty);
      await ctl.start();
      expect(p.calls.where((c) => c == 'showConsentFormIfRequired'), hasLength(1));
      ctl.placementActive(false);
      await ctl.refreshConsentState();
      await _settle();
      expect(p.calls.where((c) => c == 'showConsentFormIfRequired'), hasLength(1), reason: 'inactive: no second form');
    });

    test('an answered form is re-read; consent then allows ads and the SDK starts (FR-3, FR-25)', () async {
      final (p, s) = await required0();
      p.status = CmpStatus.obtained;
      s.c.read(adsControllerProvider.notifier).placementActive(true);
      await _settle();
      expect(p.calls, ['showConsentFormIfRequired', 'consentStatus', 'purpose1Refused', 'privacyOptionsRequired', 'initialize']);
      expect(s.log, contains('exactsize.ads outcome=FORM_SHOWN'));
      expect(s.c.read(adsControllerProvider).sdkReady, isTrue);
    });

    test('a form that cannot load is not reopened this session (FR-4)', () async {
      final (p, s) = await required0();
      p.form = FormResult.failed;
      final ctl = s.c.read(adsControllerProvider.notifier);
      ctl.placementActive(true);
      await _settle();
      ctl.placementActive(true);
      await _settle();
      expect(p.calls.where((c) => c == 'showConsentFormIfRequired'), hasLength(1));
      expect(s.c.read(adsControllerProvider).dismissedThisSession, isTrue);
      expect(s.log, contains('exactsize.ads outcome=FORM_FAILED'));
    });

    test('ad-free while the form is open: its result is ignored (CR-6)', () async {
      final e = _Switchable(AdFreeState.notAdFree);
      final gate = Completer<FormResult>();
      final p = _GatedForm(gate);
      final s = _setup(p, e);
      await s.c.read(adsControllerProvider.notifier).start();
      s.c.read(adsControllerProvider.notifier).placementActive(true);
      await _settle();
      e.set(AdFreeState.adFree);
      p.status = CmpStatus.obtained;
      gate.complete(FormResult.shown);
      await _settle();
      expect(p.calls, isNot(contains('initialize')));
    });

    test('withdrawal through Ad choices stops ads; an options failure is logged (FR-8, FR-9)', () async {
      final p = FakeAdsPlatform(status: CmpStatus.obtained);
      final s = _setup(p, const AlwaysNotAdFree());
      final ctl = s.c.read(adsControllerProvider.notifier);
      await ctl.start();
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: true), isTrue);
      p.refused = true;
      expect(await ctl.openAdChoices(), AdChoicesResult.shown);
      expect(s.c.read(adsControllerProvider).consent, ConsentState.refused);
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: true), isFalse);
      p.options = FormResult.failed;
      expect(await ctl.openAdChoices(), AdChoicesResult.failed);
      expect(s.log.last, 'exactsize.ads outcome=OPTIONS_FAILED');
    });

    test('a second request inside 30 s is refused, after 30 s allowed (FR-18)', () async {
      var now = DateTime(2026);
      final s = _setup(FakeAdsPlatform(status: CmpStatus.notRequired), const AlwaysNotAdFree(), clock: () => now);
      final ctl = s.c.read(adsControllerProvider.notifier);
      await ctl.start();
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: true), isTrue);
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: false), isFalse);
      ctl.markRequested(AdPlacement.pick);
      now = now.add(const Duration(seconds: 29));
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: true), isFalse);
      now = now.add(const Duration(seconds: 1));
      expect(ctl.mayRequest(AdPlacement.pick, placementActive: true), isTrue);
    });
  });
}

class _GatedForm extends FakeAdsPlatform {
  _GatedForm(this.gate) : super(status: CmpStatus.required);
  final Completer<FormResult> gate;
  @override
  Future<FormResult> showConsentFormIfRequired() {
    calls.add('showConsentFormIfRequired');
    return gate.future;
  }
}
