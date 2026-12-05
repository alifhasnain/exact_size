import 'dart:async';

import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/data/ad_free_service.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:exact_size/features/ad_free/presentation/remove_ads_controller.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_billing_gateway.dart';

/// FEAT-026-T12 (tech section 2.5): the Remove-ads screen states, against the real service and a fake gateway.
class _MemoryCache implements AdFreeCache {
  AdFreeRecord? record;

  @override
  Future<AdFreeRecord?> read() async => record;

  @override
  Future<bool> write(AdFreeRecord r) async {
    record = r;
    return true;
  }
}

class _Harness {
  _Harness(this.gateway);
  final FakeBillingGateway gateway;
  late final service = AdFreeService(
    gateway: () => gateway,
    cache: _MemoryCache(),
    log: AdFreeLog((_) {}),
    firstFrame: () => Completer<void>().future,
    listenToLifecycle: false,
  );
  late final container = ProviderContainer(overrides: [adFreeServiceProvider.overrideWithValue(service)]);
  final seen = <RemoveAdsState>[];

  RemoveAdsState get state => container.read(removeAdsControllerProvider);
  RemoveAdsController get controller => container.read(removeAdsControllerProvider.notifier);

  /// Opens the screen and lets the first check finish.
  Future<void> open(WidgetTester t) async {
    container.listen(removeAdsControllerProvider, (_, s) => seen.add(s), fireImmediately: true);
    await t.pump();
    await t.pump();
  }

  Future<void> end(WidgetTester t) async {
    container.dispose();
    await service.dispose();
    await t.pump(const Duration(minutes: 5));
  }
}

void main() {
  testWidgets('opens in checking, then offers with Google Play\'s price verbatim (FR-7)', (t) async {
    final h = _Harness(FakeBillingGateway(offer: const OfferOk('৳ 120.00')));
    h.container.listen(removeAdsControllerProvider, (_, s) => h.seen.add(s), fireImmediately: true);
    expect(h.state.phase, RemoveAdsPhase.checking);
    expect(h.state.canBuy, isFalse);
    expect(h.state.canRestore, isTrue);
    await t.pump();
    await t.pump();
    expect((h.state.phase, h.state.price), (RemoveAdsPhase.offer, '৳ 120.00'));
    expect(h.gateway.calls, containsAll(['queryOwned', 'loadOffer']), reason: 'E14 on open');
    await h.end(t);
  });

  testWidgets('empty price or no product is unavailable; Restore stays enabled (FR-16)', (t) async {
    for (final offer in [const OfferNone(), const OfferNone(BillingFailure.network)]) {
      final h = _Harness(FakeBillingGateway(offer: offer));
      await h.open(t);
      expect(h.state.phase, RemoveAdsPhase.unavailable);
      expect(h.state.canRestore, isTrue);
      await h.end(t);
    }
  });

  testWidgets('a hanging Play is unavailable at 10 s, Restore enabled (NFR-2)', (t) async {
    final h = _Harness(FakeBillingGateway()..hangOwned = Completer());
    await h.open(t);
    expect(h.state.phase, RemoveAdsPhase.checking);
    await t.pump(const Duration(seconds: 10));
    await t.pump();
    // the price loaded, so Buy is offered; with no price it is unavailable
    expect(h.state.phase, RemoveAdsPhase.offer);
    await h.end(t);

    final h2 = _Harness(FakeBillingGateway(offer: const OfferNone(BillingFailure.timeout))..hangOwned = Completer());
    await h2.open(t);
    await t.pump(const Duration(seconds: 10));
    await t.pump();
    expect(h2.state.phase, RemoveAdsPhase.unavailable);
    expect(h2.state.canRestore, isTrue);
    await h2.end(t);
  });

  testWidgets('a pending purchase hides Buy (FR-13, AC-4.5)', (t) async {
    final h = _Harness(FakeBillingGateway(owned: const OwnedOk(Ownership.pending)));
    await h.open(t);
    expect(h.state.phase, RemoveAdsPhase.pending);
    expect(h.state.canBuy, isFalse);
    expect(h.state.canRestore, isTrue);
    await h.end(t);
  });

  testWidgets('already ad-free opens in done', (t) async {
    final h = _Harness(FakeBillingGateway(owned: const OwnedOk(Ownership.purchased)));
    await h.service.verify();
    await h.open(t);
    expect(h.state.phase, RemoveAdsPhase.done);
    expect(h.state.canRestore, isFalse);
    await h.end(t);
  });

  testWidgets('Buy then cancel returns to the offer with no message (FR-14)', (t) async {
    final h = _Harness(FakeBillingGateway());
    await h.open(t);
    await h.controller.buy();
    expect(h.gateway.calls, contains('launchPurchase'));
    h.gateway.emit(PurchaseUpdate.cancelled);
    await t.pump();
    expect((h.state.phase, h.state.notice, h.state.busy), (RemoveAdsPhase.offer, RemoveAdsNotice.none, false));
    await h.end(t);
  });

  testWidgets('Buy then PURCHASED, or PENDING, or an error', (t) async {
    final h = _Harness(FakeBillingGateway());
    await h.open(t);
    await h.controller.buy();
    h.gateway.emit(PurchaseUpdate.error);
    await t.pump();
    expect((h.state.phase, h.state.notice), (RemoveAdsPhase.offer, RemoveAdsNotice.error));
    await h.controller.buy();
    expect(h.state.notice, RemoveAdsNotice.none, reason: 'the next tap clears the line');
    h.gateway.emit(PurchaseUpdate.pending);
    await t.pump();
    expect(h.state.phase, RemoveAdsPhase.pending);
    h.gateway.emit(PurchaseUpdate.purchased);
    await t.pump();
    expect(h.state.phase, RemoveAdsPhase.done);
    expect(h.service.current, AdFreeState.adFree);
    await h.end(t);
  });

  testWidgets('Buy answered "already owned" runs a restore and ends in done (FR-15)', (t) async {
    final h = _Harness(FakeBillingGateway(launch: LaunchResult.alreadyOwned));
    await h.open(t);
    h.gateway.owned = const OwnedOk(Ownership.purchased);
    await h.controller.buy();
    await t.pump();
    expect(h.state.phase, RemoveAdsPhase.done);
    await h.end(t);
  });

  testWidgets('Buy that cannot open: unavailable or error line, keys enabled again', (t) async {
    for (final (launch, notice) in [
      (LaunchResult.unavailable, RemoveAdsNotice.unavailable),
      (LaunchResult.error, RemoveAdsNotice.error),
    ]) {
      final h = _Harness(FakeBillingGateway(launch: launch));
      await h.open(t);
      await h.controller.buy();
      expect((h.state.notice, h.state.busy, h.state.canBuy), (notice, false, true));
      await h.end(t);
    }
  });

  testWidgets('Restore: found, none, pending and no answer (FR-10)', (t) async {
    final h = _Harness(FakeBillingGateway());
    await h.open(t);
    await h.controller.restore();
    expect((h.state.phase, h.state.notice), (RemoveAdsPhase.offer, RemoveAdsNotice.restoreNone));
    h.gateway.owned = const OwnedNoAnswer(BillingFailure.network);
    await h.controller.restore();
    expect((h.state.phase, h.state.notice), (RemoveAdsPhase.offer, RemoveAdsNotice.unavailable));
    h.gateway.owned = const OwnedOk(Ownership.pending);
    await h.controller.restore();
    expect(h.state.phase, RemoveAdsPhase.pending);
    h.gateway.owned = const OwnedOk(Ownership.purchased);
    await h.controller.restore();
    expect(h.state.phase, RemoveAdsPhase.done);
    await h.end(t);
  });

  testWidgets('a purchase finished elsewhere shows done', (t) async {
    final h = _Harness(FakeBillingGateway());
    await h.open(t);
    h.gateway.owned = const OwnedOk(Ownership.purchased);
    await h.service.verify(); // for example a resume check
    await t.pump();
    expect(h.state.phase, RemoveAdsPhase.done);
    await h.end(t);
  });

  testWidgets('while a call runs both keys are disabled', (t) async {
    final hang = Completer<OwnedQuery>();
    final h = _Harness(FakeBillingGateway());
    await h.open(t);
    h.gateway.hangOwned = hang;
    unawaited(h.controller.restore());
    await t.pump();
    expect((h.state.busy, h.state.canBuy, h.state.canRestore), (true, false, false));
    hang.complete(const OwnedOk(Ownership.none));
    await t.pump();
    expect(h.state.busy, isFalse);
    await h.end(t);
  });
}
