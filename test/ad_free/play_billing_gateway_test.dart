import 'dart:async';

import 'package:exact_size/features/ad_free/data/play_billing_gateway.dart';
import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
// ignore: implementation_imports
import 'package:in_app_purchase_android/src/billing_client_wrappers/pending_purchases_params_wrapper.dart';

/// FEAT-026-T07 (tech section 4 mapping, tech 1.1 V7 rule): Play results to gateway results.
const _id = PlayBillingGateway.productId;
const _ok = BillingResultWrapper(responseCode: BillingResponse.ok);

PurchaseWrapper _purchase(PurchaseStateWrapper state, {String product = _id, bool acked = false, String token = 'tok'}) =>
    PurchaseWrapper(
      orderId: '[PLACEHOLDER]',
      packageName: '[PLACEHOLDER]',
      purchaseTime: 0,
      purchaseToken: token,
      signature: '[PLACEHOLDER]',
      products: [product],
      isAutoRenewing: false,
      originalJson: '{}',
      isAcknowledged: acked,
      purchaseState: state,
    );

PurchasesResultWrapper _purchases(BillingResponse code, [List<PurchaseWrapper> list = const []]) =>
    PurchasesResultWrapper(responseCode: code, billingResult: BillingResultWrapper(responseCode: code), purchasesList: list);

ProductDetailsResponseWrapper _details(BillingResponse code, {String? price, String product = _id}) => ProductDetailsResponseWrapper(
      billingResult: BillingResultWrapper(responseCode: code),
      productDetailsList: [
        if (price != null)
          ProductDetailsWrapper(
            description: '',
            name: '',
            productId: product,
            productType: ProductType.inapp,
            title: '',
            oneTimePurchaseOfferDetails:
                OneTimePurchaseOfferDetailsWrapper(formattedPrice: price, priceAmountMicros: 0, priceCurrencyCode: 'XXX'),
          ),
      ],
    );

class _FakeClient extends BillingClient {
  _FakeClient(this.onUpdated, UserSelectedAlternativeBillingListener? alt) : super(onUpdated, alt);
  final PurchasesUpdatedListener onUpdated;

  bool ready = true;
  Future<PurchasesResultWrapper> Function() purchases = () async => _purchases(BillingResponse.ok);
  ProductDetailsResponseWrapper details = _details(BillingResponse.ok, price: 'BDT 99.00');
  BillingResponse launch = BillingResponse.ok;
  Object? ackThrows;
  final calls = <String>[];
  final acked = <String>[];
  int connects = 0;
  final launchArgs = <Map<String, Object?>>[];

  int count(String c) => calls.where((x) => x == c).length;

  @override
  Future<BillingResultWrapper> startConnection({
    required OnBillingServiceDisconnected onBillingServiceDisconnected,
    BillingChoiceMode billingChoiceMode = BillingChoiceMode.playBillingOnly,
    PendingPurchasesParamsWrapper? pendingPurchasesParams,
  }) async {
    connects++;
    return ready ? _ok : const BillingResultWrapper(responseCode: BillingResponse.billingUnavailable);
  }

  @override
  Future<void> endConnection() async => calls.add('endConnection');

  @override
  Future<bool> isReady() async => ready;

  @override
  Future<PurchasesResultWrapper> queryPurchases(ProductType productType) {
    calls.add('queryPurchases');
    return purchases();
  }

  @override
  Future<ProductDetailsResponseWrapper> queryProductDetails({required List<ProductWrapper> productList}) async {
    calls.add('queryProductDetails');
    return details;
  }

  @override
  Future<BillingResultWrapper> launchBillingFlow({
    required String product,
    String? offerToken,
    String? accountId,
    String? obfuscatedProfileId,
    String? oldProduct,
    String? purchaseToken,
    ReplacementMode? replacementMode,
  }) async {
    calls.add('launchBillingFlow');
    launchArgs.add({'product': product, 'accountId': accountId, 'obfuscatedProfileId': obfuscatedProfileId});
    return BillingResultWrapper(responseCode: launch);
  }

  @override
  Future<BillingResultWrapper> acknowledgePurchase(String purchaseToken) async {
    calls.add('acknowledgePurchase');
    if (ackThrows case final e?) throw e;
    acked.add(purchaseToken);
    return _ok;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeClient client;
  late PlayBillingGateway gateway;

  void make(void Function(_FakeClient c)? setUp) {
    gateway = PlayBillingGateway(
      manager: () => BillingClientManager(billingClientFactory: (onUpdated, alt) => client = _FakeClient(onUpdated, alt)..also(setUp)),
    );
  }

  tearDown(() => gateway.dispose());

  group('queryOwned', () {
    test('OK + PURCHASED: purchased, an unacknowledged purchase is acknowledged (FR-8)', () async {
      make((c) => c.purchases = () async => _purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.purchased)]));
      expect(await gateway.queryOwned(), const OwnedOk(Ownership.purchased));
      await Future<void>.delayed(Duration.zero);
      expect(client.acked, ['tok']);
    });

    test('an acknowledge failure still gives purchased', () async {
      make((c) => c
        ..purchases = (() async => _purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.purchased)]))
        ..ackThrows = StateError('offline'));
      expect(await gateway.queryOwned(), const OwnedOk(Ownership.purchased));
    });

    test('an acknowledged purchase is not acknowledged again', () async {
      make((c) => c.purchases = () async => _purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.purchased, acked: true)]));
      expect(await gateway.queryOwned(), const OwnedOk(Ownership.purchased));
      expect(client.count('acknowledgePurchase'), 0);
    });

    test('OK + only PENDING: pending', () async {
      make((c) => c.purchases = () async => _purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.pending)]));
      expect(await gateway.queryOwned(), const OwnedOk(Ownership.pending));
    });

    test('OK + none, other product IDs only, or unspecified state: none', () async {
      for (final list in [
        <PurchaseWrapper>[],
        [_purchase(PurchaseStateWrapper.purchased, product: 'other')],
        [_purchase(PurchaseStateWrapper.unspecified_state)],
      ]) {
        make((c) => c.purchases = () async => _purchases(BillingResponse.ok, list));
        expect(await gateway.queryOwned(), const OwnedOk(Ownership.none));
        expect(client.count('acknowledgePurchase'), 0, reason: 'never acknowledges another product');
        gateway.dispose();
      }
      make(null);
    });

    test('a client that is not ready is no answer even if the query would say OK (T01 V7)', () async {
      make((c) => c.ready = false);
      expect(await gateway.queryOwned(), const OwnedNoAnswer(BillingFailure.unavailable));
      expect(client.count('queryPurchases'), 0);
    });

    test('every Play error code is no answer, mapped', () async {
      const map = {
        BillingResponse.billingUnavailable: BillingFailure.unavailable,
        BillingResponse.serviceUnavailable: BillingFailure.serviceError,
        BillingResponse.serviceTimeout: BillingFailure.serviceError,
        BillingResponse.networkError: BillingFailure.network,
        BillingResponse.developerError: BillingFailure.developerError,
        BillingResponse.error: BillingFailure.other,
        BillingResponse.featureNotSupported: BillingFailure.other,
      };
      for (final MapEntry(key: code, value: failure) in map.entries) {
        make((c) => c.purchases = () async => _purchases(code));
        expect(await gateway.queryOwned(), OwnedNoAnswer(failure), reason: code.name);
        gateway.dispose();
      }
      make(null);
    });

    test('serviceDisconnected is no answer and is not retried', () async {
      make((c) => c.purchases = () async => _purchases(BillingResponse.serviceDisconnected));
      expect(await gateway.queryOwned(), const OwnedNoAnswer(BillingFailure.serviceError));
      expect(client.count('queryPurchases'), 1);
    });

    testWidgets('a hanging call is a timeout at 10 s; a throwing call is no answer', (t) async {
      make((c) => c.purchases = () => Completer<PurchasesResultWrapper>().future);
      OwnedQuery? answer;
      unawaited(gateway.queryOwned().then((a) => answer = a));
      await t.pump(const Duration(milliseconds: 9990));
      expect(answer, isNull);
      await t.pump(const Duration(milliseconds: 20));
      expect(answer, const OwnedNoAnswer(BillingFailure.timeout));
      client.purchases = () async => throw StateError('boom');
      expect(await gateway.queryOwned(), const OwnedNoAnswer(BillingFailure.other));
    });
  });

  group('loadOffer and launchPurchase', () {
    test('the price is Play\'s formatted string verbatim (FR-7); empty or missing price is no offer', () async {
      make(null);
      expect((await gateway.loadOffer() as OfferOk).formattedPrice, 'BDT 99.00');
      client.details = _details(BillingResponse.ok, price: '  ');
      expect(await gateway.loadOffer(), isA<OfferNone>().having((o) => o.failure, 'failure', isNull));
      client.details = _details(BillingResponse.ok);
      expect(await gateway.loadOffer(), isA<OfferNone>());
      client.details = _details(BillingResponse.ok, price: '1', product: 'other');
      expect(await gateway.loadOffer(), isA<OfferNone>());
      client.details = _details(BillingResponse.networkError);
      expect((await gateway.loadOffer() as OfferNone).failure, BillingFailure.network);
      client.ready = false;
      expect((await gateway.loadOffer() as OfferNone).failure, BillingFailure.unavailable);
    });

    test('launch: sheet shown with the product only, no account or profile ID (FR-11)', () async {
      make(null);
      expect(await gateway.launchPurchase(), LaunchResult.sheetShown);
      expect(client.launchArgs.single, {'product': _id, 'accountId': null, 'obfuscatedProfileId': null});
      expect(client.calls, containsAllInOrder(['queryProductDetails', 'launchBillingFlow']));
    });

    test('launch results: already owned, unavailable, error; no product or not ready is unavailable', () async {
      make(null);
      for (final (code, result) in [
        (BillingResponse.itemAlreadyOwned, LaunchResult.alreadyOwned),
        (BillingResponse.billingUnavailable, LaunchResult.unavailable),
        (BillingResponse.serviceDisconnected, LaunchResult.unavailable),
        (BillingResponse.developerError, LaunchResult.error),
        (BillingResponse.error, LaunchResult.error),
      ]) {
        client.launch = code;
        expect(await gateway.launchPurchase(), result, reason: code.name);
      }
      client.details = _details(BillingResponse.ok);
      expect(await gateway.launchPurchase(), LaunchResult.unavailable);
      client.ready = false;
      expect(await gateway.launchPurchase(), LaunchResult.unavailable);
    });
  });

  group('updates', () {
    test('purchase flow results map to updates; only this product counts', () async {
      make(null);
      await gateway.queryOwned(); // connects
      final got = <PurchaseUpdate>[];
      gateway.updates.listen(got.add);
      client.onUpdated(_purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.purchased, token: 'new')]));
      client.onUpdated(_purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.pending)]));
      client.onUpdated(_purchases(BillingResponse.ok, [_purchase(PurchaseStateWrapper.purchased, product: 'other')]));
      client.onUpdated(_purchases(BillingResponse.userCanceled));
      client.onUpdated(_purchases(BillingResponse.itemAlreadyOwned));
      client.onUpdated(_purchases(BillingResponse.error));
      await Future<void>.delayed(Duration.zero);
      expect(got, [
        PurchaseUpdate.purchased,
        PurchaseUpdate.pending,
        PurchaseUpdate.cancelled,
        PurchaseUpdate.alreadyOwned,
        PurchaseUpdate.error,
      ]);
      expect(client.acked, ['new']);
    });

    test('dispose ends the connection and no reconnect follows', () async {
      make(null);
      await gateway.queryOwned();
      final before = client.connects;
      gateway.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(client.calls, contains('endConnection'));
      expect(client.connects, before);
      make(null); // for tearDown
    });
  });
}

extension<T> on T {
  T also(void Function(T)? f) {
    f?.call(this);
    return this;
  }
}
