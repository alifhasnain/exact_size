import 'dart:async';

import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/domain/ad_placement.dart';
import 'package:exact_size/features/ads/presentation/ad_slot.dart';
import 'package:exact_size/features/ads/presentation/ads_controller.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_ads_platform.dart';

const _banner = ValueKey('fake-banner');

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
}

class _Harness {
  _Harness({CmpStatus status = CmpStatus.notRequired, AdFreeEntitlement? entitlement})
      : platform = FakeAdsPlatform(status: status),
        entitlement = entitlement ?? const AlwaysNotAdFree();
  final FakeAdsPlatform platform;
  final AdFreeEntitlement entitlement;
  final log = <String>[];
  var now = DateTime(2026);
  late final container = ProviderContainer(overrides: [
    adsPlatformProvider.overrideWithValue(platform),
    adFreeEntitlementProvider.overrideWithValue(entitlement),
    adsLogProvider.overrideWithValue(AdsOutcomeLog(log.add)),
    adsSettleProvider.overrideWithValue(const Duration(milliseconds: 40)),
    adsClockProvider.overrideWithValue(() => now),
  ]);
  final active = ValueNotifier(true);
  final nav = GlobalKey<NavigatorState>();

  Future<void> pump(WidgetTester t) async {
    addTearDown(container.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        navigatorKey: nav,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(children: [
            const Text('controls'),
            ValueListenableBuilder(
              valueListenable: active,
              builder: (_, a, _) => AdSlot(placement: AdPlacement.pick, active: a),
            ),
          ]),
        ),
      ),
    ));
    unawaited(container.read(adsControllerProvider.notifier).start());
    await settle(t);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  double slotHeight(WidgetTester t) => t.getSize(find.byType(AdSlot)).height;
  int get loads => platform.calls.where((c) => c == 'loadBanner').length;
}

class _SlowInit extends FakeAdsPlatform {
  final ready = Completer<void>();
  @override
  Future<SdkInit> initialize() async {
    await ready.future;
    return super.initialize();
  }
}

void main() {
  testWidgets('SDK ready after the screen settled: the banner still loads (G2 phone)', (t) async {
    final p = _SlowInit();
    final c = ProviderContainer(overrides: [
      adsPlatformProvider.overrideWithValue(p),
      adFreeEntitlementProvider.overrideWithValue(const AlwaysNotAdFree()),
      adsLogProvider.overrideWithValue(AdsOutcomeLog((_) {})),
      adsSettleProvider.overrideWithValue(const Duration(milliseconds: 40)),
    ]);
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: Scaffold(body: AdSlot(placement: AdPlacement.pick, active: true))),
    ));
    await t.pumpAndSettle();
    expect(p.calls, isNot(contains('loadBanner')));
    p.ready.complete();
    await t.idle();
    expect(c.read(adsControllerProvider).sdkReady, isTrue);
    // The real phone drew no frame here without AdSlot._loadAfterFrame (profile build, 2026-12-05); the
    // test binding schedules one anyway, so this checks the late-ready path, not the frame request.
    await t.pump();
    expect(p.calls, contains('loadBanner'));
  });

  testWidgets('loads one banner when allowed; semantics label once (FR-14, FR-16, AC-2.5)', (t) async {
    final h = _Harness();
    final sem = t.ensureSemantics();
    await h.pump(t);
    expect(find.byKey(_banner), findsOneWidget);
    expect(h.loads, 1);
    expect(h.slotHeight(t), 16 + 1 + 8 + 50);
    expect(find.bySemanticsLabel('Advertisement'), findsOneWidget);
    expect(h.log, contains('exactsize.ads outcome=LOAD_OK'));
    sem.dispose();
  });

  testWidgets('zero height for each collapse cause (FR-17, AC-2.3)', (t) async {
    for (final (name, setUp) in <(String, _Harness Function())>[
      ('consent required', () => _Harness(status: CmpStatus.required)),
      ('ad-free', () => _Harness(entitlement: const FixedAdFree(AdFreeState.adFree))),
      ('unknown entitlement', () => _Harness(entitlement: const FixedAdFree(AdFreeState.unknown))),
      ('load failed', () => _Harness()..platform.bannerFails = true),
    ]) {
      final h = setUp();
      await h.pump(t);
      expect(h.slotHeight(t), 0, reason: name);
      expect(find.byKey(_banner), findsNothing, reason: name);
    }
    final kb = _Harness();
    await kb.pump(t);
    expect(kb.slotHeight(t), greaterThan(0));
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(t.view.resetViewInsets);
    await t.pump();
    expect(kb.slotHeight(t), 0, reason: 'keyboard open');
  });

  testWidgets('released when inactive, when a route is pushed and when paused (FR-20)', (t) async {
    final h = _Harness();
    await h.pump(t);
    h.active.value = false;
    await h.settle(t);
    expect(h.platform.banners.single.disposed, isTrue);
    expect(find.byKey(_banner), findsNothing);

    h.now = h.now.add(const Duration(seconds: 31));
    h.active.value = true;
    await h.settle(t);
    expect(find.byKey(_banner), findsOneWidget);
    h.nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('crop'))));
    await t.pumpAndSettle();
    expect(h.platform.banners[1].disposed, isTrue);

    h.nav.currentState!.pop();
    await t.pumpAndSettle();
    h.now = h.now.add(const Duration(seconds: 31));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await h.settle(t);
    final last = h.platform.banners.last;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await h.settle(t);
    expect(last.disposed, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('a late load is disposed and attached nowhere (FR-20)', (t) async {
    final h = _Harness();
    final pending = Completer<LoadedBanner?>();
    h.platform.pendingBanner = pending;
    await h.pump(t);
    h.active.value = false;
    await h.settle(t);
    final late = FakeBanner();
    pending.complete(late);
    await h.settle(t);
    expect(late.disposed, isTrue);
    expect(find.byKey(_banner), findsNothing);
  });

  testWidgets('ad-free and withdrawal remove the banner within 1 s (FR-8, FR-28)', (t) async {
    final e = _Switchable(AdFreeState.notAdFree);
    final h = _Harness(entitlement: e);
    await h.pump(t);
    expect(find.byKey(_banner), findsOneWidget);
    e.set(AdFreeState.adFree);
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(_banner), findsNothing);
    expect(h.platform.banners.single.disposed, isTrue);

    final w = _Harness(status: CmpStatus.obtained);
    await w.pump(t);
    expect(find.byKey(_banner), findsOneWidget);
    w.platform.refused = true;
    unawaited(w.container.read(adsControllerProvider.notifier).openAdChoices());
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(_banner), findsNothing);
    expect(w.platform.banners.single.disposed, isTrue);
  });

  testWidgets('one load per visit and none inside 30 s (FR-18)', (t) async {
    final h = _Harness();
    await h.pump(t);
    for (var i = 0; i < 3; i++) {
      h.active.value = false;
      await h.settle(t);
      h.active.value = true;
      await h.settle(t);
    }
    expect(h.loads, 1, reason: 'inside 30 s');
    h.now = h.now.add(const Duration(seconds: 30));
    h.active.value = false;
    await h.settle(t);
    h.active.value = true;
    await h.settle(t);
    expect(h.loads, 2);
  });
}
