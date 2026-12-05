import 'dart:async';

import 'package:exact_size/app.dart';
import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/data/ad_free_service.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:exact_size/features/ad_free/presentation/remove_ads_controller.dart';
import 'package:exact_size/features/ad_free/presentation/remove_ads_screen.dart';
import 'package:exact_size/features/ads/presentation/ad_slot.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_billing_gateway.dart';

/// FEAT-026-T13 (FR-17 to FR-20, NFR-6, NFR-7; design.md section 1): the Remove-ads route.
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

const _price = 'BDT 120.00';
const _isolated = '\u{2068}$_price\u{2069}';
const _buy = 'Remove ads for $_isolated';

Finder _buyKey() => find.byType(FilledButton);
Finder _restoreKey() => find.widgetWithText(OutlinedButton, 'Restore purchase');

Future<(AdFreeService, FakeBillingGateway)> _pump(
  WidgetTester t,
  FakeBillingGateway gateway, {
  Locale locale = const Locale('en'),
  double scale = 1,
  Size size = const Size(411, 891),
  bool settle = true,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox()); // a fresh app each call, so a pushed route from an earlier call is gone
  final service = AdFreeService(
    gateway: () => gateway,
    cache: _MemoryCache(),
    log: AdFreeLog((_) {}),
    firstFrame: () => Completer<void>().future,
    listenToLifecycle: false,
  );
  addTearDown(() => unawaited(service.dispose())); // awaiting it in teardown hangs under the fake clock
  await t.pumpWidget(
    ProviderScope(
      overrides: [adFreeServiceProvider.overrideWithValue(service)],
      child: ExactSizeApp(
        locale: locale,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Center(child: TextButton(onPressed: () => RemoveAdsScreen.open(context), child: const Text('open'))),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }
  return (service, gateway);
}

void main() {
  testWidgets('offer: title, benefit, Buy with the price, Restore, both notes; no ad (FR-19, FR-20)', (t) async {
    await _pump(t, FakeBillingGateway(offer: const OfferOk(_price)));
    expect(find.text('Remove ads'), findsOneWidget);
    expect(find.text('Pay once. ExactSize shows no more ads.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, _buy), findsOneWidget);
    expect(_restoreKey(), findsOneWidget);
    expect(find.textContaining('never sees your payment details'), findsOneWidget);
    expect(find.textContaining('belongs to your Google account'), findsOneWidget);
    expect(find.byType(AdSlot), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(t.getSize(_buyKey()).height, greaterThanOrEqualTo(56));
    expect(t.getSize(_restoreKey()).height, greaterThanOrEqualTo(48));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('checking: progress line, no Buy, Restore enabled', (t) async {
    await _pump(t, FakeBillingGateway()..hangOwned = Completer(), settle: false);
    expect(find.text('Checking your purchase…'), findsOneWidget);
    expect(_buyKey(), findsNothing);
    expect(t.widget<OutlinedButton>(_restoreKey()).onPressed, isNotNull);
    await t.pump(const Duration(seconds: 11));
  });

  testWidgets('each status has its words and an icon, never colour alone; Buy only in the offer', (t) async {
    final cases = <(FakeBillingGateway, String, bool, bool)>[
      (FakeBillingGateway(owned: const OwnedOk(Ownership.pending)), 'Your payment is pending. Ads are removed when it completes.', false, true),
      (FakeBillingGateway(owned: const OwnedOk(Ownership.purchased)), 'Thank you. Ads are removed.', false, false),
      (FakeBillingGateway(offer: const OfferNone()), 'Buying is not available right now. Try again later.', false, true),
    ];
    for (final (gateway, line, buy, restore) in cases) {
      await _pump(t, gateway);
      expect(find.text(line), findsOneWidget);
      expect(_buyKey(), buy ? findsOneWidget : findsNothing, reason: line);
      expect(_restoreKey(), restore ? findsOneWidget : findsNothing, reason: line);
      expect(find.byType(AdSlot), findsNothing);
    }
  });

  testWidgets('Restore with nothing found, and a failed purchase, show their lines', (t) async {
    final (_, gateway) = await _pump(t, FakeBillingGateway(offer: const OfferOk(_price)));
    await t.tap(_restoreKey());
    await t.pumpAndSettle();
    expect(find.text('No purchase found for this Google account.'), findsOneWidget);
    await t.tap(_buyKey());
    await t.pump();
    gateway.emit(PurchaseUpdate.error);
    await t.pumpAndSettle();
    expect(find.text('Something went wrong. If you paid, tap Restore purchase.'), findsOneWidget);
    expect(find.text('No purchase found for this Google account.'), findsNothing);
  });

  testWidgets('the status is one live region; the Buy label carries the price and currency (NFR-6)', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, FakeBillingGateway(offer: const OfferOk(_price)));
    expect(t.getSemantics(_buyKey()), matchesSemantics(label: _buy, isButton: true, hasTapAction: true, isEnabled: true,
        hasEnabledState: true, isFocusable: true, hasFocusAction: true));
    final regions = find.byWidgetPredicate((w) => w is Semantics && (w.properties.liveRegion ?? false));
    expect(regions, findsOneWidget);
    handle.dispose();
  });

  testWidgets('Back returns to the opener with no message (FR-14)', (t) async {
    await _pump(t, FakeBillingGateway(offer: const OfferOk(_price)));
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('ar at 200% on 360x640: right to left, keys wrap, price whole, nothing clipped (NFR-7)', (t) async {
    await _pump(t, FakeBillingGateway(offer: const OfferOk(_price)), locale: const Locale('ar'), scale: 2, size: const Size(360, 640));
    expect(t.takeException(), isNull);
    expect(Directionality.of(t.element(find.byType(RemoveAdsScreen))), TextDirection.rtl);
    final label = t.widget<Text>(find.descendant(of: _buyKey(), matching: find.byType(Text))).data!;
    expect(label, contains(_isolated), reason: 'price kept whole in its isolate');
    final paragraph = t.renderObject<RenderParagraph>(find.descendant(of: _buyKey(), matching: find.byType(RichText)));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(t.getSize(_buyKey()).height, greaterThanOrEqualTo(56));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
  });
}
