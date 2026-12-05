import 'dart:async';

import 'package:exact_size/features/ad_free/domain/billing_gateway.dart';

/// Scriptable [BillingGateway] for FEAT-026 tests: answers, hangs, throws, updates, call counts.
class FakeBillingGateway implements BillingGateway {
  FakeBillingGateway({
    this.owned = const OwnedOk(Ownership.none),
    this.offer = const OfferOk('[PLACEHOLDER: price]'),
    this.launch = LaunchResult.sheetShown,
  });

  /// Next answers. A [Completer] that is never completed makes the call hang.
  OwnedQuery owned;
  Offer offer;
  LaunchResult launch;
  Completer<OwnedQuery>? hangOwned;
  Object? throwOnQuery;

  final calls = <String>[];
  int get queries => calls.where((c) => c == 'queryOwned').length;
  bool disposed = false;

  final _updates = StreamController<PurchaseUpdate>.broadcast();
  void emit(PurchaseUpdate u) => _updates.add(u);

  @override
  Future<OwnedQuery> queryOwned() async {
    calls.add('queryOwned');
    if (throwOnQuery case final e?) throw e;
    if (hangOwned case final c?) return c.future;
    return owned;
  }

  @override
  Future<Offer> loadOffer() async {
    calls.add('loadOffer');
    return offer;
  }

  @override
  Future<LaunchResult> launchPurchase() async {
    calls.add('launchPurchase');
    return launch;
  }

  @override
  Stream<PurchaseUpdate> get updates => _updates.stream;

  @override
  void dispose() {
    calls.add('dispose');
    disposed = true;
  }
}
