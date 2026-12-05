import 'package:exact_size/app.dart';
import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/presentation/ads_controller.dart';
import 'package:exact_size/features/ads/presentation/ads_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_ads_platform.dart';

/// FEAT-025-T19 (FR-7 to FR-10, FR-27, FR-32, CR-3; design.md section 3): the explainer's Ads section.
const _unavailable = "This can't open right now. Try again later.";

class _Harness {
  _Harness({FakeAdsPlatform? platform, this.entitlement = const AlwaysNotAdFree(), this.opener, this.onRemoveAds})
      : platform = platform ?? FakeAdsPlatform();
  final FakeAdsPlatform platform;
  final AdFreeEntitlement entitlement;
  final UrlOpener? opener;
  final VoidCallback? onRemoveAds;
  final opened = <Uri>[];

  Future<ProviderContainer> pump(
    WidgetTester t, {
    Locale locale = const Locale('en'),
    double scale = 1,
    Size size = const Size(411, 891),
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = ProviderContainer(
      overrides: [
        adsPlatformProvider.overrideWithValue(platform),
        adFreeEntitlementProvider.overrideWithValue(entitlement),
        adsLogProvider.overrideWithValue(AdsOutcomeLog((_) {})),
        adsUrlOpenerProvider.overrideWithValue(
          opener ??
              (url) async {
                opened.add(url);
                return true;
              },
        ),
      ],
    );
    addTearDown(c.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: ExactSizeApp(
          locale: locale,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: AdsSection(textColor: Colors.black, onRemoveAds: onRemoveAds),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await c.read(adsControllerProvider.notifier).start();
    await t.pumpAndSettle();
    return c;
  }
}

Finder _row() => find.ancestor(of: find.byIcon(Icons.tune), matching: find.byType(InkWell));

void main() {
  testWidgets('not ad-free, consent obtained: a tappable Ad choices row opens the options form (FR-7, FR-9)', (t) async {
    final h = _Harness(platform: FakeAdsPlatform(status: CmpStatus.obtained, optionsRequired: true));
    await h.pump(t);
    expect(find.text('Ads'), findsOneWidget);
    expect(find.text('Ad choices'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(t.widget<InkWell>(_row()).onTap, isNotNull);
    expect(t.getSize(_row()).height, greaterThanOrEqualTo(48));
    await t.tap(_row());
    await t.pumpAndSettle();
    expect(h.platform.calls, contains('showPrivacyOptions'));
    expect(find.text(_unavailable), findsNothing);
  });

  testWidgets('no choice needed where consent is not required: row is static with the note (FR-9)', (t) async {
    await _Harness().pump(t);
    expect(find.text('No ad choice is needed where you are. Ads are not personalised.'), findsOneWidget);
    expect(t.widget<InkWell>(_row()).onTap, isNull);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('ad-free: "Ads are removed", nothing to tap (FR-8)', (t) async {
    await _Harness(entitlement: const FixedAdFree(AdFreeState.adFree)).pump(t);
    expect(find.text('Ads are removed on this phone.'), findsOneWidget);
    expect(find.text('Ad choices'), findsNothing);
    expect(t.widget<InkWell>(_row()).onTap, isNull);
  });

  testWidgets('unknown entitlement: tap shows the neutral message, no platform call (FR-27)', (t) async {
    final h = _Harness(entitlement: const FixedAdFree(AdFreeState.unknown));
    await h.pump(t);
    await t.tap(_row());
    await t.pump();
    expect(find.text(_unavailable), findsOneWidget);
    expect(h.platform.calls, isEmpty);
  });

  testWidgets('options form fails: neutral message (FR-32)', (t) async {
    final h = _Harness(
      platform: FakeAdsPlatform(status: CmpStatus.obtained, optionsRequired: true, options: FormResult.failed),
    );
    await h.pump(t);
    await t.tap(_row());
    await t.pump();
    expect(find.text(_unavailable), findsOneWidget);
  });

  testWidgets('policy link opens the https URL; false or a throw shows the neutral message (FR-10, CR-3)', (t) async {
    expect(Uri.parse(adsPolicyUrl).scheme, 'https');
    final ok = _Harness();
    await ok.pump(t);
    await t.tap(find.text('Privacy policy'));
    await t.pump();
    expect(ok.opened, [Uri.parse(adsPolicyUrl)]);
    expect(find.text(_unavailable), findsNothing);

    for (final opener in <UrlOpener>[(_) async => false, (_) async => throw StateError('no browser')]) {
      await _Harness(opener: opener).pump(t);
      await t.pump(const Duration(seconds: 5)); // the previous run's message has gone
      await t.pumpAndSettle();
      expect(find.text(_unavailable), findsNothing);
      await t.tap(find.text('Privacy policy'));
      await t.pump();
      expect(find.text(_unavailable), findsOneWidget);
    }
  });

  testWidgets('ar at 200% on 360x640: right to left, nothing clipped, row and link at least 48 dp (NFR-4)', (t) async {
    await _Harness(platform: FakeAdsPlatform(status: CmpStatus.obtained, optionsRequired: true))
        .pump(t, locale: const Locale('ar'), scale: 2, size: const Size(360, 640));
    expect(t.takeException(), isNull);
    expect(Directionality.of(t.element(find.byType(AdsSection))), TextDirection.rtl);
    expect(t.getRect(find.byIcon(Icons.tune)).right, greaterThan(300), reason: 'icon starts at the right edge');
    expect(t.getSize(_row()).height, greaterThanOrEqualTo(48));
    expect(t.getSize(find.byType(TextButton)).height, greaterThanOrEqualTo(48));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
  });

  // FEAT-025-T21: the translated section fits every locale at 200% on the smallest screen.
  for (final locale in const ['es', 'pt', 'hi', 'id', 'ar']) {
    testWidgets('$locale at 200% on 360x640: translated, nothing clipped, targets at least 48 dp (T21)', (t) async {
      await _Harness(platform: FakeAdsPlatform(status: CmpStatus.notRequired)).pump(t, locale: Locale(locale), scale: 2, size: const Size(360, 640));
      expect(t.takeException(), isNull);
      expect(find.text('Ad choices'), findsNothing, reason: 'still English');
      expect(find.text('Privacy policy'), findsNothing, reason: 'still English');
      expect(t.getSize(_row()).height, greaterThanOrEqualTo(48));
      expect(t.getSize(find.byType(TextButton)).height, greaterThanOrEqualTo(48));
    });
  }

  // FEAT-026-T14 (FR-17, AC-6.3; design.md section 2): the one Remove ads row.
  Finder removeAdsRow() => find.ancestor(of: find.byIcon(Icons.shopping_bag_outlined), matching: find.byType(InkWell));

  for (final state in [AdFreeState.notAdFree, AdFreeState.unknown]) {
    testWidgets('${state.name}: Remove ads row below Ad choices, 56 dp, one tap calls the callback once (FR-17)', (t) async {
      var taps = 0;
      await _Harness(entitlement: FixedAdFree(state), onRemoveAds: () => taps++).pump(t);
      expect(find.text('Remove ads'), findsOneWidget);
      expect(t.getRect(removeAdsRow()).top, greaterThanOrEqualTo(t.getRect(_row()).bottom), reason: 'directly below Ad choices');
      expect(t.getRect(removeAdsRow()).bottom, lessThanOrEqualTo(t.getRect(find.text('Privacy policy')).top));
      expect(t.getSize(removeAdsRow()).height, greaterThanOrEqualTo(56));
      await t.tap(removeAdsRow());
      await t.pump();
      expect(taps, 1);
    });
  }

  testWidgets('ad-free: no Remove ads row; Ad choices reads "Ads are removed" (FR-17)', (t) async {
    var taps = 0;
    await _Harness(entitlement: const FixedAdFree(AdFreeState.adFree), onRemoveAds: () => taps++).pump(t);
    expect(find.text('Remove ads'), findsNothing);
    expect(find.text('Ads are removed on this phone.'), findsOneWidget);
  });

  testWidgets('no callback, no row', (t) async {
    await _Harness().pump(t);
    expect(find.text('Remove ads'), findsNothing);
  });
}
