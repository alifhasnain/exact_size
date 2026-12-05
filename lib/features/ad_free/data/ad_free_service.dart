/// FEAT-026's [AdFreeEntitlement]: cache first, Google Play after the first frame (tech section 2.3).
library;

import 'dart:async';

import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter/widgets.dart';

class AdFreeService implements AdFreeEntitlement {
  AdFreeService({
    required BillingGateway Function() gateway,
    AdFreeCache? cache,
    this._log = const AdFreeLog(),
    DateTime Function()? now,
    Future<void> Function()? firstFrame,
    this.listenToLifecycle = true,
  })  : _newGateway = gateway,
        _cache = cache ?? AdFreeCache(),
        _now = now ?? DateTime.now,
        _firstFrame = firstFrame ?? (() => WidgetsBinding.instance.waitUntilFirstFrameRasterized);

  /// FR-3b: with no cache, `unknown` ends at the earlier of a Play error or this bound.
  static const bound = Duration(seconds: 10);

  /// Every Play call gives up after this (FR-21, NFR-2).
  static const callTimeout = Duration(seconds: 10);

  /// E12: timer retries after a failed check, then triggers only (FR-9e, OQ-T4).
  static const retryDelays = [Duration(seconds: 60), Duration(seconds: 120), Duration(seconds: 240)];

  final BillingGateway Function() _newGateway;
  final AdFreeCache _cache;
  final AdFreeLog _log;
  final DateTime Function() _now;
  final Future<void> Function() _firstFrame;
  final bool listenToLifecycle;

  final _changes = StreamController<AdFreeState>.broadcast();
  final _purchaseUpdates = StreamController<PurchaseUpdate>.broadcast();

  AdFreeState _state = AdFreeState.unknown;
  DateTime? _verifiedAt;
  bool _pending = false;
  bool _started = false;
  bool _disposed = false;
  int _retries = 0;
  BillingGateway? _gateway;
  StreamSubscription<PurchaseUpdate>? _updatesSub;
  Future<OwnedQuery>? _inFlight;
  Timer? _boundTimer;
  Timer? _retryTimer;
  AppLifecycleListener? _lifecycle;
  Future<void> _writes = Future.value();

  @override
  AdFreeState get current => _state;

  @override
  Stream<AdFreeState> get changes => _changes.stream;

  /// A purchase is waiting for payment (FR-13); for the Remove-ads screen.
  bool get pending => _pending;

  /// Purchase-flow updates for the Remove-ads screen (FR-13 to FR-15).
  Stream<PurchaseUpdate> get purchaseUpdates => _purchaseUpdates.stream;

  /// E1: called once from `main()`. Reads the cache only; Play waits for the first frame (NFR-1).
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _boundTimer = Timer(bound, () {
      if (_state != AdFreeState.unknown) return;
      _log.log(AdFreeOutcome.boundReached);
      _set(AdFreeState.notAdFree); // E9: unverified, never written
    });
    final record = await _cache.read();
    if (_disposed) return;
    if (record != null && _state == AdFreeState.unknown) {
      _verifiedAt = record.verifiedAt;
      _log.log(record.state == AdFreeState.adFree ? AdFreeOutcome.cacheAdFree : AdFreeOutcome.cacheNotAdFree);
      _set(record.state); // E2
    } else if (record == null) {
      _log.log(AdFreeOutcome.cacheNone); // E3
    }
    if (listenToLifecycle) _lifecycle = AppLifecycleListener(onResume: onResume);
    await _firstFrame();
    if (_disposed) return;
    unawaited(verify());
  }

  /// E13: re-check on resume only when the last answer is old, from the future, or missing (FR-9b).
  void onResume() {
    final at = _verifiedAt;
    if (at == null || AdFreeRecord(AdFreeState.notAdFree, at).isStale(_now())) unawaited(verify());
  }

  /// E4: one Play query at a time; a second caller joins the running one (FR-9). Never throws.
  Future<OwnedQuery> verify() => _inFlight ??= _query().whenComplete(() => _inFlight = null);

  /// The product price for the Remove-ads screen. Never throws.
  Future<Offer> loadOffer() async {
    try {
      return await _ensureGateway().loadOffer().timeout(callTimeout, onTimeout: () => const OfferNone(BillingFailure.timeout));
    } on Object {
      return const OfferNone(BillingFailure.other);
    }
  }

  /// Opens Google Play's purchase sheet; "already owned" runs a restore (FR-15). Never throws.
  Future<LaunchResult> buy() async {
    LaunchResult result;
    try {
      result = await _ensureGateway().launchPurchase().timeout(callTimeout, onTimeout: () => LaunchResult.error);
    } on Object {
      result = LaunchResult.error;
    }
    if (result == LaunchResult.alreadyOwned) {
      _log.log(AdFreeOutcome.alreadyOwned);
      unawaited(verify());
    }
    return result;
  }

  Future<OwnedQuery> _query() async {
    OwnedQuery answer;
    try {
      answer = await _ensureGateway()
          .queryOwned()
          .timeout(callTimeout, onTimeout: () => const OwnedNoAnswer(BillingFailure.timeout));
    } on Object {
      answer = const OwnedNoAnswer(BillingFailure.other);
    }
    if (_disposed) return answer;
    switch (answer) {
      case OwnedOk(ownership: Ownership.purchased):
        _definitive(AdFreeState.adFree, AdFreeOutcome.verifiedAdFree); // E5
      case OwnedOk(ownership: Ownership.none):
        _definitive(AdFreeState.notAdFree, AdFreeOutcome.verifiedNotAdFree); // E6, also a silent revoke (FR-12)
      case OwnedOk(ownership: Ownership.pending):
        _pending = true; // E7: no change to a known state, nothing written (FR-6, FR-13, OQ-T8)
        _log.log(AdFreeOutcome.verifiedPending);
        if (_state == AdFreeState.unknown) _set(AdFreeState.notAdFree);
      case OwnedNoAnswer(:final failure):
        _failed(failure); // E8
    }
    return answer;
  }

  void _definitive(AdFreeState state, AdFreeOutcome outcome) {
    _pending = false;
    _retries = 0;
    _retryTimer?.cancel();
    _verifiedAt = _now();
    _log.log(outcome);
    _set(state);
    _write(state);
  }

  void _failed(BillingFailure failure) {
    _log.log(failure == BillingFailure.unavailable ? AdFreeOutcome.billingUnavailable : AdFreeOutcome.noAnswer);
    if (failure == BillingFailure.unavailable) _dropGateway(); // the plugin must not keep reconnecting (R3)
    if (_state == AdFreeState.unknown) _set(AdFreeState.notAdFree); // FR-3b: unverified, never written
    if (_retries < retryDelays.length && !(_retryTimer?.isActive ?? false)) {
      _retryTimer = Timer(retryDelays[_retries++], () => unawaited(verify()));
    }
  }

  void _onPurchaseUpdate(PurchaseUpdate update) {
    if (_disposed) return;
    switch (update) {
      case PurchaseUpdate.purchased:
        _definitive(AdFreeState.adFree, AdFreeOutcome.purchased); // E10: emits before the write (FR-22)
      case PurchaseUpdate.pending:
        _pending = true;
        _log.log(AdFreeOutcome.purchasePending);
      case PurchaseUpdate.cancelled:
        _log.log(AdFreeOutcome.purchaseCancelled);
      case PurchaseUpdate.error:
        _log.log(AdFreeOutcome.purchaseFailed);
      case PurchaseUpdate.alreadyOwned:
        _log.log(AdFreeOutcome.alreadyOwned);
        unawaited(verify()); // E11: restore (FR-15)
    }
    _purchaseUpdates.add(update);
  }

  BillingGateway _ensureGateway() {
    if (_gateway case final g?) return g;
    final g = _newGateway();
    _updatesSub = g.updates.listen(_onPurchaseUpdate);
    return _gateway = g;
  }

  void _dropGateway() {
    _updatesSub?.cancel();
    _updatesSub = null;
    _gateway?.dispose();
    _gateway = null;
  }

  /// FR-4: never back to `unknown`; emits only on a change (FR-2).
  void _set(AdFreeState state) {
    if (state == AdFreeState.unknown || state == _state) return;
    _boundTimer?.cancel();
    _state = state;
    _changes.add(state);
  }

  /// Serialised: the last definitive answer is the one on disk (NFR-3).
  void _write(AdFreeState state) {
    final record = AdFreeRecord(state, _verifiedAt!);
    _writes = _writes.then((_) async {
      if (!await _cache.write(record)) _log.log(AdFreeOutcome.cacheWriteFailed);
    });
  }

  /// For tests and shutdown.
  Future<void> dispose() async {
    _disposed = true;
    _boundTimer?.cancel();
    _retryTimer?.cancel();
    _lifecycle?.dispose();
    _dropGateway();
    await _writes;
    await _changes.close();
    await _purchaseUpdates.close();
  }
}
