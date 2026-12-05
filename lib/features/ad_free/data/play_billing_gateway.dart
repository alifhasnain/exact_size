/// The only file that talks to Google Play Billing (FEAT-026 tech section 4, ADR-009).
///
/// Purchase tokens stay in this file: never logged, stored or returned (FR-23). Never consumes (FR-1),
/// never sends an account or profile ID (FR-11).
library;

import 'dart:async';

import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';

class PlayBillingGateway implements BillingGateway {
  PlayBillingGateway({BillingClientManager Function()? manager}) : _manager = (manager ?? BillingClientManager.new)() {
    _sub = _manager.purchasesUpdatedStream.listen(_onUpdated);
  }

  /// The one-time, non-consumable product in Play Console. shortcut: placeholder until the product
  /// exists (tasks E3); Play answers "no such product" until then, and a release checklist row blocks it.
  static const productId = '[PLACEHOLDER]';

  /// Every Play call gives up after this (FR-21).
  static const callTimeout = Duration(seconds: 10);

  final BillingClientManager _manager;
  late final StreamSubscription<PurchasesResultWrapper> _sub;
  final _updates = StreamController<PurchaseUpdate>.broadcast();

  @override
  Stream<PurchaseUpdate> get updates => _updates.stream;

  @override
  Future<OwnedQuery> queryOwned() => _guard(() async {
        if (!await _ready()) return const OwnedNoAnswer(BillingFailure.unavailable);
        final r = await _manager.runWithClientNonRetryable((c) => c.queryPurchases(ProductType.inapp));
        if (r.responseCode != BillingResponse.ok) return OwnedNoAnswer(_failure(r.responseCode));
        final mine = r.purchasesList.where((p) => p.products.contains(productId)).toList();
        final bought = mine.where((p) => p.purchaseState == PurchaseStateWrapper.purchased).toList();
        if (bought.isNotEmpty) {
          for (final p in bought.where((p) => !p.isAcknowledged)) {
            unawaited(_acknowledge(p.purchaseToken)); // FR-8: errors ignored, retried at the next query
          }
          return const OwnedOk(Ownership.purchased);
        }
        if (mine.any((p) => p.purchaseState == PurchaseStateWrapper.pending)) return const OwnedOk(Ownership.pending);
        return const OwnedOk(Ownership.none);
      }, const OwnedNoAnswer(BillingFailure.timeout), const OwnedNoAnswer(BillingFailure.other));

  @override
  Future<Offer> loadOffer() => _guard(() async {
        if (!await _ready()) return const OfferNone(BillingFailure.unavailable);
        final r = await _details();
        if (r.billingResult.responseCode != BillingResponse.ok) return OfferNone(_failure(r.billingResult.responseCode));
        for (final d in r.productDetailsList) {
          final price = d.oneTimePurchaseOfferDetails?.formattedPrice ?? '';
          if (d.productId == productId && price.trim().isNotEmpty) return OfferOk(price); // verbatim (FR-7)
        }
        return const OfferNone();
      }, const OfferNone(BillingFailure.timeout), const OfferNone(BillingFailure.other));

  @override
  Future<LaunchResult> launchPurchase() => _guard(() async {
        if (!await _ready()) return LaunchResult.unavailable;
        // The plugin launches only a product it has fetched in this process.
        final details = await _details();
        if (details.billingResult.responseCode != BillingResponse.ok) return _launchFailure(details.billingResult.responseCode);
        if (!details.productDetailsList.any((d) => d.productId == productId)) return LaunchResult.unavailable;
        final r = await _manager.runWithClientNonRetryable((c) => c.launchBillingFlow(product: productId));
        return switch (r.responseCode) {
          BillingResponse.ok => LaunchResult.sheetShown,
          BillingResponse.itemAlreadyOwned => LaunchResult.alreadyOwned,
          final code => _launchFailure(code),
        };
      }, LaunchResult.error, LaunchResult.error);

  @override
  void dispose() {
    unawaited(_sub.cancel());
    unawaited(_updates.close());
    try {
      _manager.dispose();
    } on Object {
      // already disposed
    }
  }

  /// A client that is not connected may still answer `ok` with nothing in it (T01 V7), so it is never trusted.
  Future<bool> _ready() => _manager.runWithClientNonRetryable((c) => c.isReady());

  Future<ProductDetailsResponseWrapper> _details() => _manager.runWithClientNonRetryable((c) => c.queryProductDetails(
      productList: const [ProductWrapper(productId: productId, productType: ProductType.inapp)]));

  Future<void> _acknowledge(String token) async {
    try {
      await _manager.runWithClientNonRetryable((c) => c.acknowledgePurchase(token)).timeout(callTimeout);
    } on Object {
      // FR-8: the next successful query acknowledges again
    }
  }

  void _onUpdated(PurchasesResultWrapper r) {
    if (_updates.isClosed) return;
    final update = switch (r.responseCode) {
      BillingResponse.ok => _okUpdate(r.purchasesList),
      BillingResponse.userCanceled => PurchaseUpdate.cancelled,
      BillingResponse.itemAlreadyOwned => PurchaseUpdate.alreadyOwned,
      _ => PurchaseUpdate.error,
    };
    if (update != null) _updates.add(update);
  }

  /// Only this product counts (PRD section 8); a PURCHASED one is acknowledged at once (FR-8).
  PurchaseUpdate? _okUpdate(List<PurchaseWrapper> purchases) {
    final mine = purchases.where((p) => p.products.contains(productId)).toList();
    final bought = mine.where((p) => p.purchaseState == PurchaseStateWrapper.purchased).toList();
    if (bought.isNotEmpty) {
      for (final p in bought.where((p) => !p.isAcknowledged)) {
        unawaited(_acknowledge(p.purchaseToken));
      }
      return PurchaseUpdate.purchased;
    }
    if (mine.any((p) => p.purchaseState == PurchaseStateWrapper.pending)) return PurchaseUpdate.pending;
    return null;
  }

  static BillingFailure _failure(BillingResponse code) => switch (code) {
        BillingResponse.billingUnavailable => BillingFailure.unavailable,
        BillingResponse.serviceUnavailable || BillingResponse.serviceDisconnected || BillingResponse.serviceTimeout =>
          BillingFailure.serviceError,
        BillingResponse.networkError => BillingFailure.network,
        BillingResponse.developerError => BillingFailure.developerError,
        _ => BillingFailure.other,
      };

  static LaunchResult _launchFailure(BillingResponse code) => switch (_failure(code)) {
        BillingFailure.unavailable || BillingFailure.serviceError => LaunchResult.unavailable,
        _ => LaunchResult.error,
      };

  /// Timeout and `try/catch` on every call (FR-21); never throws.
  static Future<T> _guard<T>(Future<T> Function() call, T onTimeout, T onError) async {
    try {
      return await call().timeout(callTimeout, onTimeout: () => onTimeout);
    } on Object {
      return onError;
    }
  }
}
