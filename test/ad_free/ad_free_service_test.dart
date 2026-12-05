import 'dart:async';
import 'dart:io';

import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/data/ad_free_service.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_billing_gateway.dart';

/// FEAT-026-T04 (tech section 2.3, events E1 to E14): the ad-free state machine, against fakes.
class _FakeCache implements AdFreeCache {
  _FakeCache([this.record]);
  AdFreeRecord? record;
  final writes = <AdFreeRecord>[];
  final order = <String>[];

  @override
  Future<AdFreeRecord?> read() async => record;

  @override
  Future<bool> write(AdFreeRecord r) async {
    order.add('write ${r.state.name}');
    writes.add(r);
    record = r;
    return true;
  }
}

final _t0 = DateTime.utc(2026, 12, 5, 10);

class _Harness {
  _Harness({AdFreeRecord? cached, FakeBillingGateway? gateway})
      : cache = _FakeCache(cached),
        gateway = gateway ?? FakeBillingGateway();

  final _FakeCache cache;
  final FakeBillingGateway gateway;
  final firstFrame = Completer<void>();
  final emitted = <AdFreeState>[];
  final logs = <String>[];
  int gatewaysMade = 0;
  DateTime now = _t0;
  late final AdFreeService service = AdFreeService(
    gateway: () {
      gatewaysMade++;
      gateway.disposed = false;
      return gateway;
    },
    cache: cache,
    log: AdFreeLog(logs.add),
    now: () => now,
    firstFrame: () => firstFrame.future,
  );

  /// Starts the service; Play is asked only when [frame] is true (the first frame is drawn).
  Future<void> start(WidgetTester t, {bool frame = true}) async {
    service.changes.listen((s) {
      emitted.add(s);
      cache.order.add('emit ${s.name}');
    });
    unawaited(service.start());
    await t.pump();
    if (frame) {
      firstFrame.complete();
      await t.pump();
    }
  }

  Future<void> end(WidgetTester t) async {
    await service.dispose();
    await t.pump(const Duration(minutes: 10)); // no timer left behind
  }
}

AdFreeRecord _rec(AdFreeState s, [DateTime? at]) => AdFreeRecord(s, at ?? _t0);

void main() {
  testWidgets('E1, E2: a valid cache gives a definitive state at once, before Play is asked', (t) async {
    final h = _Harness(cached: _rec(AdFreeState.adFree), gateway: FakeBillingGateway(owned: const OwnedOk(Ownership.purchased)));
    await h.start(t, frame: false);
    expect(h.service.current, AdFreeState.adFree);
    expect(h.gateway.queries, 0, reason: 'no billing call before the first frame (NFR-1)');
    expect(h.gatewaysMade, 0);
    h.firstFrame.complete();
    await t.pump();
    expect(h.gateway.queries, 1);
    expect(h.emitted, [AdFreeState.adFree], reason: 'no repeat for the same value (FR-2)');
    await h.end(t);
  });

  testWidgets('E3, E5: no cache + OK owned gives adFree and writes it', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedOk(Ownership.purchased)));
    await h.start(t);
    expect(h.service.current, AdFreeState.adFree);
    await t.pump();
    expect(h.cache.writes.single.state, AdFreeState.adFree);
    expect(h.logs, containsAllInOrder(['exactsize.adfree outcome=CACHE_NONE', 'exactsize.adfree outcome=VERIFIED_AD_FREE']));
    await h.end(t);
  });

  testWidgets('E6: no cache + OK none gives notAdFree and writes it', (t) async {
    final h = _Harness();
    await h.start(t);
    await t.pump();
    expect(h.service.current, AdFreeState.notAdFree);
    expect(h.cache.writes.single.state, AdFreeState.notAdFree);
    await h.end(t);
  });

  testWidgets('E8: no cache + error gives notAdFree at once, unverified and not written', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedNoAnswer(BillingFailure.network)));
    await h.start(t);
    await t.pump();
    expect(h.service.current, AdFreeState.notAdFree);
    expect(h.cache.writes, isEmpty, reason: 'FR-6');
    await h.end(t);
  });

  testWidgets('E9: no cache + silence gives notAdFree at 10 s, not written; a late answer still counts (AC-7.6)', (t) async {
    final h = _Harness(gateway: FakeBillingGateway()..hangOwned = Completer());
    await h.start(t);
    await t.pump(const Duration(milliseconds: 9900));
    expect(h.service.current, AdFreeState.unknown);
    await t.pump(const Duration(milliseconds: 100));
    expect(h.service.current, AdFreeState.notAdFree);
    expect(h.cache.writes, isEmpty);
    expect(h.logs, contains('exactsize.adfree outcome=BOUND_REACHED'));
    // The hanging query has timed out by now; the next check answers "owned".
    h.gateway
      ..hangOwned = null
      ..owned = const OwnedOk(Ownership.purchased);
    await h.service.verify();
    await t.pump();
    expect(h.service.current, AdFreeState.adFree);
    await h.end(t);
  });

  testWidgets('E9 with a throw: a throwing gateway is an error, never a crash', (t) async {
    final h = _Harness(gateway: FakeBillingGateway()..throwOnQuery = StateError('boom'));
    await h.start(t);
    expect(h.service.current, AdFreeState.notAdFree);
    expect(t.takeException(), isNull);
    await h.end(t);
  });

  testWidgets('FR-4: after a definitive state, no failure kind ever yields unknown', (t) async {
    for (final failure in [
      const OwnedNoAnswer(BillingFailure.unavailable),
      const OwnedNoAnswer(BillingFailure.timeout),
      const OwnedNoAnswer(BillingFailure.other),
      const OwnedOk(Ownership.pending),
    ]) {
      final h = _Harness(cached: _rec(AdFreeState.adFree), gateway: FakeBillingGateway(owned: failure));
      await h.start(t);
      expect(h.service.current, AdFreeState.adFree, reason: '$failure');
      expect(h.emitted, [AdFreeState.adFree], reason: '$failure');
      expect(h.cache.writes, isEmpty, reason: 'error never revokes or rewrites (AC-5.3): $failure');
      await h.end(t);
    }
  });

  testWidgets('E6 revoke: cached adFree + OK none emits notAdFree and updates the file', (t) async {
    final h = _Harness(cached: _rec(AdFreeState.adFree));
    await h.start(t);
    await t.pump();
    expect(h.emitted, [AdFreeState.adFree, AdFreeState.notAdFree]);
    expect(h.cache.record!.state, AdFreeState.notAdFree);
    await h.end(t);
  });

  testWidgets('E7: OK with only a pending purchase and no cache: notAdFree unverified, no write, pending set', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedOk(Ownership.pending)));
    await h.start(t);
    await t.pump();
    expect(h.service.current, AdFreeState.notAdFree);
    expect(h.service.pending, isTrue);
    expect(h.cache.writes, isEmpty);
    await h.end(t);
  });

  testWidgets('E10: a PURCHASED update emits adFree before the cache write', (t) async {
    final h = _Harness();
    await h.start(t);
    await t.pump();
    h.cache.order.clear();
    final updates = <PurchaseUpdate>[];
    h.service.purchaseUpdates.listen(updates.add);
    h.gateway.emit(PurchaseUpdate.purchased);
    await t.pump();
    expect(h.service.current, AdFreeState.adFree);
    expect(h.cache.order, ['emit adFree', 'write adFree']);
    expect(updates, [PurchaseUpdate.purchased]);
    await h.end(t);
  });

  testWidgets('E11: pending, cancelled and error updates change no state; already owned runs a restore', (t) async {
    final h = _Harness();
    await h.start(t);
    await t.pump();
    for (final u in [PurchaseUpdate.pending, PurchaseUpdate.cancelled, PurchaseUpdate.error]) {
      h.gateway.emit(u);
      await t.pump();
    }
    expect(h.service.current, AdFreeState.notAdFree);
    expect(h.service.pending, isTrue);
    expect(h.gateway.queries, 1);
    h.gateway.owned = const OwnedOk(Ownership.purchased);
    h.gateway.emit(PurchaseUpdate.alreadyOwned);
    await t.pump();
    expect(h.gateway.queries, 2);
    expect(h.service.current, AdFreeState.adFree);
    await h.end(t);
  });

  testWidgets('E4: concurrent triggers share one Play query', (t) async {
    final hang = Completer<OwnedQuery>();
    final h = _Harness(gateway: FakeBillingGateway()..hangOwned = hang);
    await h.start(t);
    final a = h.service.verify();
    final b = h.service.verify();
    expect(h.gateway.queries, 1);
    hang.complete(const OwnedOk(Ownership.none));
    expect(await a, await b);
    await h.end(t);
  });

  testWidgets('E8, E12: retries at 60, 120 and 240 s, then stop; a definitive answer resets them', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedNoAnswer(BillingFailure.serviceError)));
    await h.start(t);
    expect(h.gateway.queries, 1);
    for (final (i, d) in AdFreeService.retryDelays.indexed) {
      await t.pump(d - const Duration(seconds: 1));
      expect(h.gateway.queries, i + 1);
      await t.pump(const Duration(seconds: 1));
      expect(h.gateway.queries, i + 2);
    }
    await t.pump(const Duration(hours: 1));
    expect(h.gateway.queries, 4, reason: 'at most 3 timer retries per process');
    await h.end(t);
  });

  testWidgets('billing unavailable drops the gateway so the plugin stops reconnecting (R3)', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedNoAnswer(BillingFailure.unavailable)));
    await h.start(t);
    expect(h.gateway.disposed, isTrue);
    expect(h.logs, contains('exactsize.adfree outcome=BILLING_UNAVAILABLE'));
    await t.pump(AdFreeService.retryDelays.first);
    expect(h.gatewaysMade, 2, reason: 'a retry makes a fresh one');
    await h.end(t);
  });

  testWidgets('E13: resume asks Play only when the last answer is over 24 h old, in the future, or missing', (t) async {
    final h = _Harness(cached: _rec(AdFreeState.notAdFree));
    await h.start(t);
    await t.pump();
    final after = h.gateway.queries; // the first-frame check
    h.now = _t0.add(const Duration(hours: 23));
    h.cache.record = null; // irrelevant: resume uses the last answer's time
    h.service.onResume();
    await t.pump();
    expect(h.gateway.queries, after, reason: 'answered at t0 by the first-frame check');
    h.now = _t0.add(const Duration(hours: 25));
    h.service.onResume();
    await t.pump();
    expect(h.gateway.queries, after + 1);
    h.now = _t0.subtract(const Duration(days: 1)); // clock set back: last answer is in the future
    h.service.onResume();
    await t.pump();
    expect(h.gateway.queries, after + 2);
    await h.end(t);
  });

  testWidgets('E13: the app lifecycle resume reaches onResume', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(owned: const OwnedNoAnswer(BillingFailure.network)));
    await h.start(t);
    final before = h.gateway.queries;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(h.gateway.queries, before + 1, reason: 'never verified, so resume checks');
    await h.end(t);
  });

  testWidgets('E14: buy passes through; already owned runs a restore (FR-15); offer timeouts are none', (t) async {
    final h = _Harness(gateway: FakeBillingGateway(launch: LaunchResult.alreadyOwned));
    await h.start(t);
    await t.pump();
    final q = h.gateway.queries;
    h.gateway.owned = const OwnedOk(Ownership.purchased);
    expect(await h.service.buy(), LaunchResult.alreadyOwned);
    await t.pump();
    expect(h.gateway.queries, q + 1);
    expect(h.service.current, AdFreeState.adFree);
    expect(await h.service.loadOffer(), isA<OfferOk>());
    await h.end(t);
  });

  testWidgets('changes never errors and never repeats a value', (t) async {
    final h = _Harness(cached: _rec(AdFreeState.notAdFree));
    final errors = <Object>[];
    h.service.changes.listen(null, onError: errors.add);
    await h.start(t);
    for (var i = 0; i < 3; i++) {
      await h.service.verify();
    }
    h.gateway.throwOnQuery = StateError('x');
    await h.service.verify();
    await t.pump();
    expect(h.emitted, [AdFreeState.notAdFree]);
    expect(errors, isEmpty);
    await h.end(t);
  });

  test('no periodic timer in the service (FR-9, NFR-9)', () {
    expect(RegExp(r'Timer\.periodic|Stream\.periodic').hasMatch(_source()), isFalse);
  });
}

String _source() => File('lib/features/ad_free/data/ad_free_service.dart').readAsStringSync();
