import 'dart:async';
import 'dart:io';

import 'package:exact_size/app.dart';
import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/data/ad_free_service.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:exact_size/features/ad_free/presentation/remove_ads_controller.dart';
import 'package:exact_size/features/ad_free/presentation/remove_ads_screen.dart';
import 'package:exact_size/features/ads/data/ads_module.dart';
import 'package:exact_size/features/ads/data/ads_outcome_log.dart';
import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/presentation/ads_controller.dart';
import 'package:exact_size/features/ads/presentation/ads_section.dart';
import 'package:exact_size/features/privacy/presentation/privacy_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test/ad_free/fake_billing_gateway.dart';
import '../test/ads/fake_ads_platform.dart';

/// FEAT-026-T15, gate G2 (manual, not in CI; design.md section 5): the Remove-ads screen and the
/// explainer row in each state, for one phone screenshot each, with a scripted gateway (test code only;
/// G1 decision 4, option a). Build with `-t integration_test/remove_ads_demo.dart` (debug), write the
/// state name to `files/demo_state` with `adb shell run-as`, then restart the activity.
/// States: row, adfree_row, checking, offer, pending, done, unavailable, restore_none, arabic.
/// No Google Play, no ad SDK, no photo.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final f = File('${support.path}/demo_state');
  final name = f.existsSync() ? f.readAsStringSync().trim() : 'offer';
  const price = 'BDT 120.00'; // illustrative, not the real price (OQ-2)

  final gateway = switch (name) {
    'checking' => FakeBillingGateway()..hangOwned = Completer(),
    'pending' => FakeBillingGateway(owned: const OwnedOk(Ownership.pending)),
    'done' => FakeBillingGateway(owned: const OwnedOk(Ownership.purchased)),
    'unavailable' => FakeBillingGateway(owned: const OwnedNoAnswer(BillingFailure.unavailable), offer: const OfferNone()),
    _ => FakeBillingGateway(offer: const OfferOk(price)),
  };
  final service = AdFreeService(
    gateway: () => gateway,
    cache: _NoCache(),
    log: AdFreeLog((_) {}),
    firstFrame: () => Completer<void>().future,
    listenToLifecycle: false,
  );
  final explainer = name == 'row' || name == 'adfree_row';
  final container = ProviderContainer(
    overrides: [
      adFreeServiceProvider.overrideWithValue(service),
      adsPlatformProvider.overrideWithValue(FakeAdsPlatform(status: CmpStatus.obtained, optionsRequired: true)),
      adFreeEntitlementProvider
          .overrideWithValue(FixedAdFree(name == 'adfree_row' ? AdFreeState.adFree : AdFreeState.notAdFree)),
      adsLogProvider.overrideWithValue(AdsOutcomeLog((_) {})),
      adsUrlOpenerProvider.overrideWithValue((_) async => false),
    ],
  );
  if (explainer) await container.read(adsControllerProvider.notifier).start();
  final arabic = name == 'arabic';
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: ExactSizeApp(
        locale: Locale(arabic ? 'ar' : 'en'),
        home: Builder(
          builder: (context) => MediaQuery(
            // The 200% check without touching the phone's font setting.
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(arabic ? 2 : 1)),
            child: explainer ? const _ExplainerAtAds() : const RemoveAdsScreen(),
          ),
        ),
      ),
    ),
  );
  if (name == 'restore_none') {
    await Future<void>.delayed(const Duration(seconds: 2));
    await container.read(removeAdsControllerProvider.notifier).restore();
  }
}

/// The explainer scrolled to its Ads section.
class _ExplainerAtAds extends StatefulWidget {
  const _ExplainerAtAds();

  @override
  State<_ExplainerAtAds> createState() => _ExplainerAtAdsState();
}

class _ExplainerAtAdsState extends State<_ExplainerAtAds> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ads = _find(context);
      if (ads != null) Scrollable.ensureVisible(ads, alignment: 0.5);
    });
  }

  BuildContext? _find(BuildContext root) {
    BuildContext? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget is AdsSection) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    (root as Element).visitChildren(visit);
    return found;
  }

  @override
  Widget build(BuildContext context) => const PrivacyScreen();
}

class _NoCache implements AdFreeCache {
  @override
  Future<AdFreeRecord?> read() async => null;

  @override
  Future<bool> write(AdFreeRecord r) async => true;
}
