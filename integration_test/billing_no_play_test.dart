// FEAT-026-T07 (tech 1.1 section 4, T01 V7): the real Play gateway on a phone without Google Play
// (CI API 28 image, NO_PLAY=true) gives no false "owned/none" answer, answers within 10 s and does
// not spin reconnecting. On a phone with Play it checks the same bounds.
import 'package:exact_size/features/ad_free/data/play_billing_gateway.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
// ignore: implementation_imports
import 'package:in_app_purchase_android/src/billing_client_wrappers/pending_purchases_params_wrapper.dart';
import 'package:integration_test/integration_test.dart';

const noPlay = bool.fromEnvironment('NO_PLAY');

class _CountingClient extends BillingClient {
  _CountingClient(super.onPurchasesUpdated, super.alternativeBillingListener);
  int connects = 0;

  @override
  Future<BillingResultWrapper> startConnection({
    required OnBillingServiceDisconnected onBillingServiceDisconnected,
    BillingChoiceMode billingChoiceMode = BillingChoiceMode.playBillingOnly,
    PendingPurchasesParamsWrapper? pendingPurchasesParams,
  }) {
    connects++;
    return super.startConnection(
      onBillingServiceDisconnected: onBillingServiceDisconnected,
      billingChoiceMode: billingChoiceMode,
      pendingPurchasesParams: pendingPurchasesParams,
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Play gateway without Google Play: no false answer, bounded time, no reconnect loop', (t) async {
    late _CountingClient client;
    final gateway = PlayBillingGateway(
      manager: () => BillingClientManager(billingClientFactory: (u, a) => client = _CountingClient(u, a)),
    );
    final sw = Stopwatch()..start();
    final owned = await gateway.queryOwned();
    final ownedMs = sw.elapsedMilliseconds;
    final offer = await gateway.loadOffer();
    final launch = await gateway.launchPurchase();
    final totalMs = sw.elapsedMilliseconds;
    await Future<void>.delayed(const Duration(seconds: 60));
    final connects = client.connects;
    gateway.dispose();
    // ignore: avoid_print
    print('BILLING_NO_PLAY owned=$owned ownedMs=$ownedMs offer=${offer.runtimeType} launch=${launch.name} '
        'totalMs=$totalMs connects60s=$connects');
    expect(ownedMs, lessThanOrEqualTo(10500));
    expect(connects, lessThan(5), reason: 'reconnect loop (T01 V7: about 40,000 in 60 s)');
    if (noPlay) {
      expect(owned, const OwnedNoAnswer(BillingFailure.unavailable), reason: 'never a definitive answer without Play');
      expect(offer, isA<OfferNone>());
      expect(launch, LaunchResult.unavailable);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
