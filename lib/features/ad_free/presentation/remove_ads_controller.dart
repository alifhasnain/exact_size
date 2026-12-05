/// State of the Remove-ads screen (FEAT-026 tech section 2.5, design.md section 1).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../di/injection.dart';
import '../../ads/domain/ad_free.dart';
import '../data/ad_free_service.dart';
import '../domain/billing_gateway.dart';

final adFreeServiceProvider = Provider<AdFreeService>((ref) => getIt<AdFreeService>());

/// The lasting state of the screen.
enum RemoveAdsPhase { checking, offer, pending, done, unavailable }

/// A one-off status line after the user's own action, cleared by the next tap.
enum RemoveAdsNotice { none, restoreNone, unavailable, error }

class RemoveAdsState {
  const RemoveAdsState(this.phase, {this.price, this.notice = RemoveAdsNotice.none, this.busy = false});

  final RemoveAdsPhase phase;

  /// Google Play's formatted price, verbatim (FR-7); set only in [RemoveAdsPhase.offer].
  final String? price;
  final RemoveAdsNotice notice;

  /// A Buy or Restore call is running: both keys are disabled (design.md section 1).
  final bool busy;

  bool get canBuy => phase == RemoveAdsPhase.offer && !busy;
  bool get canRestore => phase != RemoveAdsPhase.done && !busy;

  RemoveAdsState copyWith({RemoveAdsPhase? phase, String? price, RemoveAdsNotice? notice, bool? busy}) => RemoveAdsState(
        phase ?? this.phase,
        price: (phase ?? this.phase) == RemoveAdsPhase.offer ? price ?? this.price : null,
        notice: notice ?? this.notice,
        busy: busy ?? this.busy,
      );
}

/// Auto-disposed, so each opening of the screen checks Google Play again (FR-9c, E14).
final removeAdsControllerProvider =
    NotifierProvider.autoDispose<RemoveAdsController, RemoveAdsState>(RemoveAdsController.new);

class RemoveAdsController extends Notifier<RemoveAdsState> {
  AdFreeService get _service => ref.read(adFreeServiceProvider);

  @override
  RemoveAdsState build() {
    final service = _service;
    final subs = [
      // A purchase finished anywhere, or a restore, shows `done` (tech 2.5).
      service.changes.listen((s) {
        if (s == AdFreeState.adFree) state = const RemoveAdsState(RemoveAdsPhase.done);
      }),
      service.purchaseUpdates.listen(_onUpdate),
    ];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });
    if (service.current == AdFreeState.adFree) return const RemoveAdsState(RemoveAdsPhase.done);
    unawaited(Future.microtask(_open));
    return const RemoveAdsState(RemoveAdsPhase.checking);
  }

  /// E14: check ownership and load the price together; each call ends within 10 s (NFR-2).
  Future<void> _open() async {
    final (owned, offer) = await (_service.verify(), _service.loadOffer()).wait;
    if (!ref.mounted || state.phase == RemoveAdsPhase.done) return;
    state = switch ((owned, offer)) {
      _ when _service.current == AdFreeState.adFree => const RemoveAdsState(RemoveAdsPhase.done),
      (OwnedOk(ownership: Ownership.pending), _) => const RemoveAdsState(RemoveAdsPhase.pending),
      _ when _service.pending => const RemoveAdsState(RemoveAdsPhase.pending),
      (_, OfferOk(:final formattedPrice)) => RemoveAdsState(RemoveAdsPhase.offer, price: formattedPrice),
      _ => const RemoveAdsState(RemoveAdsPhase.unavailable), // no price, empty price or no answer (FR-16)
    };
  }

  /// Opens Google Play's sheet; the result arrives as a purchase update (FR-14, FR-15).
  Future<void> buy() async {
    if (!state.canBuy) return;
    state = state.copyWith(busy: true, notice: RemoveAdsNotice.none);
    final result = await _service.buy();
    // FR-15: "already owned" is a restore; the service has started the check, this joins it.
    final restored = result == LaunchResult.alreadyOwned ? await _restoreState() : null;
    if (!ref.mounted || state.phase == RemoveAdsPhase.done) return;
    state = switch (result) {
      LaunchResult.sheetShown => state.copyWith(busy: false),
      LaunchResult.alreadyOwned => restored!,
      LaunchResult.unavailable => state.copyWith(busy: false, notice: RemoveAdsNotice.unavailable),
      LaunchResult.error => state.copyWith(busy: false, notice: RemoveAdsNotice.error),
    };
  }

  /// FR-10: idempotent; maps Google Play's answer to a status line.
  Future<void> restore() async {
    if (!state.canRestore) return;
    state = state.copyWith(busy: true, notice: RemoveAdsNotice.none);
    final next = await _restoreState();
    if (ref.mounted && state.phase != RemoveAdsPhase.done) state = next;
  }

  Future<RemoveAdsState> _restoreState() async {
    final answer = await _service.verify();
    if (_service.current == AdFreeState.adFree) return const RemoveAdsState(RemoveAdsPhase.done);
    return switch (answer) {
      OwnedOk(ownership: Ownership.purchased) => const RemoveAdsState(RemoveAdsPhase.done),
      OwnedOk(ownership: Ownership.pending) => const RemoveAdsState(RemoveAdsPhase.pending),
      OwnedOk(ownership: Ownership.none) => state.copyWith(busy: false, notice: RemoveAdsNotice.restoreNone),
      OwnedNoAnswer() => state.copyWith(busy: false, notice: RemoveAdsNotice.unavailable),
    };
  }

  void _onUpdate(PurchaseUpdate update) {
    if (!ref.mounted || state.phase == RemoveAdsPhase.done) return;
    state = switch (update) {
      PurchaseUpdate.purchased => const RemoveAdsState(RemoveAdsPhase.done),
      PurchaseUpdate.pending => const RemoveAdsState(RemoveAdsPhase.pending),
      PurchaseUpdate.cancelled => state.copyWith(busy: false), // FR-14: back to the prior state, no message
      PurchaseUpdate.error => state.copyWith(busy: false, notice: RemoveAdsNotice.error),
      PurchaseUpdate.alreadyOwned => state, // the service runs a restore; `changes` brings `done`
    };
  }
}
