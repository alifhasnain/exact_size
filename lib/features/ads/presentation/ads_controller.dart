/// Ad and consent orchestration (FEAT-025 tech section 2.2). Runs only after `start()`, which the
/// pick screen calls once after its first frame; nothing in `main()` touches ads (FR-29).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/injection.dart';
import '../data/ad_units.dart';
import '../data/ads_outcome_log.dart';
import '../data/ads_platform.dart';
import '../data/consent_mapping.dart';
import '../data/gma_ads_platform.dart';
import '../domain/ad_free.dart';
import '../domain/ad_gate.dart';
import '../domain/ad_placement.dart';
import '../domain/consent_state.dart';

final class AdsStatus {
  const AdsStatus({
    this.entitlement = AdFreeState.unknown,
    this.consent = ConsentState.unknown,
    this.sdkReady = false,
    this.dismissedThisSession = false,
    this.optionsRequired = false,
  });

  final AdFreeState entitlement;
  final ConsentState consent;

  /// `initialize()` succeeded in this process (FR-25).
  final bool sdkReady;

  /// The form could not load this session; it is not reopened (FR-4).
  final bool dismissedThisSession;

  /// The CMP offers an options form here (Ad choices row is tappable; else CR-4 text).
  final bool optionsRequired;

  AdsStatus copyWith({
    AdFreeState? entitlement,
    ConsentState? consent,
    bool? sdkReady,
    bool? dismissedThisSession,
    bool? optionsRequired,
  }) => AdsStatus(
    entitlement: entitlement ?? this.entitlement,
    consent: consent ?? this.consent,
    sdkReady: sdkReady ?? this.sdkReady,
    dismissedThisSession: dismissedThisSession ?? this.dismissedThisSession,
    optionsRequired: optionsRequired ?? this.optionsRequired,
  );
}

final adsPlatformProvider = Provider<AdsPlatform>((ref) => const GmaAdsPlatform());
final adFreeEntitlementProvider = Provider<AdFreeEntitlement>((ref) => getIt<AdFreeEntitlement>());
final adsLogProvider = Provider<AdsOutcomeLog>((ref) => const AdsOutcomeLog());

/// FR-29 bound on every platform call; tests shorten it.
final adsTimeoutProvider = Provider<Duration>((ref) => adsCallTimeout);

/// FR-3: the pick placement must stay active this long before the form may open [Assumption: 1 s].
final adsSettleProvider = Provider<Duration>((ref) => const Duration(seconds: 1));

/// FR-18: minimum gap between two requests for one placement [Assumption: 30 s].
const adsCoolDown = Duration(seconds: 30);
final adsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Result of opening Ad choices: the UI shows the neutral message only for `failed` (FR-9).
enum AdChoicesResult { shown, failed }

final adsControllerProvider = NotifierProvider<AdsController, AdsStatus>(AdsController.new);

/// Read-only consent state for FEAT-027 (FR-36): no timestamp, no identifier.
final consentStateProvider = Provider<ConsentState>((ref) => ref.watch(adsControllerProvider.select((s) => s.consent)));

class AdsController extends Notifier<AdsStatus> {
  bool _started = false;
  bool _refreshed = false;
  bool _initStarted = false;
  bool _formOpen = false;
  Timer? _settle;

  /// The placement has stayed active for the settle time (cleared when it goes inactive).
  bool _settled = false;
  final _lastRequest = <AdPlacement, DateTime>{}; // memory only (FR-18)
  StreamSubscription<AdFreeState>? _sub;

  AdsPlatform get _platform => ref.read(adsPlatformProvider);
  AdsOutcomeLog get _log => ref.read(adsLogProvider);
  Future<T> _guard<T>(Future<T> Function() call, T onFailure) => guarded(call, onFailure, timeout: ref.read(adsTimeoutProvider));

  @override
  AdsStatus build() {
    ref.onDispose(() {
      _sub?.cancel();
      _settle?.cancel();
    });
    return const AdsStatus();
  }

  /// Called once after the pick screen's first frame; later calls do nothing.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    AdFreeState current;
    try {
      final entitlement = ref.read(adFreeEntitlementProvider);
      current = entitlement.current;
      _sub = entitlement.changes.listen(_onEntitlement, onError: (Object _) => _onEntitlement(AdFreeState.unknown));
    } on Object {
      current = AdFreeState.unknown; // FR-28: an interface failure fails closed
    }
    await _onEntitlement(current);
  }

  Future<void> _onEntitlement(AdFreeState s) async {
    if (!ref.mounted) return;
    state = state.copyWith(entitlement: s);
    switch (s) {
      case AdFreeState.unknown:
        _log.log(AdsOutcome.entitlementUnknown); // no consent call, no SDK start (FR-27); no timeout (CR-5)
      case AdFreeState.adFree:
        _log.log(AdsOutcome.adFree);
      case AdFreeState.notAdFree:
        await _consentThenInit();
    }
  }

  Future<void> _consentThenInit() async {
    if (!_refreshed) {
      _refreshed = true; // FR-2: once per process
      final update = await _guard(_platform.refreshConsent, ConsentUpdate.failed);
      if (!ref.mounted) return;
      if (update == ConsentUpdate.failed) _log.log(AdsOutcome.consentUpdateFailed);
    }
    await refreshConsentState();
    // Cold start: the pick screen usually settles before the first consent status arrives, and
    // _onSettled then saw no "required" (G2, real phone). Check again now that the status is known.
    if (_settled) await _onSettled();
    await _maybeInitialize();
  }

  /// Re-reads the CMP status and the TCF signal (after the form, options or a resume).
  /// Every await is followed by a mounted check: the provider can be disposed meanwhile (app_start, CI).
  Future<void> refreshConsentState() async {
    if (!ref.mounted) return;
    final status = await _guard(_platform.consentStatus, CmpStatus.unknown);
    if (!ref.mounted) return;
    final refused = status == CmpStatus.obtained && await _guard(_platform.purpose1Refused, true);
    if (!ref.mounted) return;
    final consent = consentFrom(status, purpose1Refused: refused);
    final options = status != CmpStatus.unknown && await _guard(_platform.privacyOptionsRequired, false);
    if (!ref.mounted) return;
    if (consent != state.consent) _log.log(_outcome(consent));
    state = state.copyWith(consent: consent, optionsRequired: options);
  }

  Future<void> _maybeInitialize() async {
    if (!ref.mounted || _initStarted || state.entitlement != AdFreeState.notAdFree || !state.consent.allowsAds) return;
    _initStarted = true; // FR-25: once, only after consent allows ads
    final result = await _guard(_platform.initialize, SdkInit.failed);
    if (!ref.mounted) return;
    _log.log(result == SdkInit.ready ? AdsOutcome.sdkReady : AdsOutcome.sdkFailed);
    state = state.copyWith(sdkReady: result == SdkInit.ready);
  }

  /// The pick placement reports whether it is active (route current, app resumed, idle).
  /// After it stays active for the settle time, a required consent form may open (FR-3).
  void placementActive(bool active) {
    _settle?.cancel();
    _settled = false;
    if (active) {
      _settle = Timer(ref.read(adsSettleProvider), () {
        _settled = true;
        _onSettled();
      });
    }
  }

  Future<void> _onSettled() async {
    if (!ref.mounted) return;
    final s = state;
    if (_formOpen || s.dismissedThisSession || s.entitlement != AdFreeState.notAdFree || s.consent != ConsentState.required) {
      return;
    }
    _formOpen = true;
    final result = await guarded(_platform.showConsentFormIfRequired, FormResult.failed, timeout: null);
    _formOpen = false;
    if (!ref.mounted) return;
    if (state.entitlement != AdFreeState.notAdFree) return; // CR-6: ad-free meanwhile, result ignored
    if (result == FormResult.failed) {
      _log.log(AdsOutcome.formFailed);
      state = state.copyWith(dismissedThisSession: true); // FR-4: not reopened this session
      return;
    }
    if (result == FormResult.shown) _log.log(AdsOutcome.formShown);
    await refreshConsentState();
    await _maybeInitialize();
  }

  /// Ad choices row (FR-7, FR-8): opens the CMP options form, then re-reads consent so a
  /// withdrawal stops ads at once.
  Future<AdChoicesResult> openAdChoices() async {
    final result = await guarded(_platform.showPrivacyOptions, FormResult.failed, timeout: null);
    if (!ref.mounted) return AdChoicesResult.failed;
    if (result == FormResult.failed) {
      _log.log(AdsOutcome.optionsFailed);
      return AdChoicesResult.failed;
    }
    await refreshConsentState();
    await _maybeInitialize();
    return AdChoicesResult.shown;
  }

  /// Flow A for [placement] now (FR-1, FR-17, FR-18, FR-37).
  /// [ignoreCoolDown]: re-checks a request already made (a load that just finished, or a shown ad).
  bool mayRequest(AdPlacement placement, {required bool placementActive, bool ignoreCoolDown = false}) {
    final last = _lastRequest[placement];
    final now = ref.read(adsClockProvider)();
    return mayRequestAd(
      entitlement: state.entitlement,
      consent: state.consent,
      sdkReady: state.sdkReady,
      placementActive: placementActive,
      cooledDown: ignoreCoolDown || last == null || now.difference(last) >= adsCoolDown,
      idsValid: adUnitValid(bannerUnitId()),
    );
  }

  /// Records a request for the cool-down (FR-18).
  void markRequested(AdPlacement placement) => _lastRequest[placement] = ref.read(adsClockProvider)();

  static AdsOutcome _outcome(ConsentState c) => switch (c) {
    ConsentState.unknown => AdsOutcome.consentUpdateFailed,
    ConsentState.notRequired => AdsOutcome.consentNotRequired,
    ConsentState.required => AdsOutcome.consentRequired,
    ConsentState.obtained => AdsOutcome.consentObtained,
    ConsentState.refused => AdsOutcome.consentRefused,
  };
}
