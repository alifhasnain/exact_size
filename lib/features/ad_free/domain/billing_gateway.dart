/// Store-neutral seam to Google Play Billing (FEAT-026 tech section 4, ADR-009).
///
/// Only `lib/features/ad_free/data/play_billing_gateway.dart` talks to Play. Nothing here
/// carries a purchase token, order ID, signature or account (FR-23).
library;

/// Ownership of the one ad-free product, as Play reported it.
enum Ownership { purchased, pending, none }

/// Why Play gave no definitive answer.
enum BillingFailure { unavailable, serviceError, network, developerError, timeout, other }

/// Answer to "does this account own the product?". Only [OwnedOk] is definitive (FR-6).
sealed class OwnedQuery {
  const OwnedQuery();
}

final class OwnedOk extends OwnedQuery {
  const OwnedOk(this.ownership);
  final Ownership ownership;

  @override
  bool operator ==(Object other) => other is OwnedOk && other.ownership == ownership;

  @override
  int get hashCode => ownership.hashCode;

  @override
  String toString() => 'OwnedOk(${ownership.name})';
}

final class OwnedNoAnswer extends OwnedQuery {
  const OwnedNoAnswer(this.failure);
  final BillingFailure failure;

  @override
  bool operator ==(Object other) => other is OwnedNoAnswer && other.failure == failure;

  @override
  int get hashCode => failure.hashCode;

  @override
  String toString() => 'OwnedNoAnswer(${failure.name})';
}

/// The product offer. The price is shown exactly as Play formats it (FR-7).
sealed class Offer {
  const Offer();
}

final class OfferOk extends Offer {
  const OfferOk(this.formattedPrice);
  final String formattedPrice;
}

final class OfferNone extends Offer {
  const OfferNone([this.failure]);

  /// Null when Play answered OK but has no such product.
  final BillingFailure? failure;
}

enum LaunchResult { sheetShown, alreadyOwned, unavailable, error }

/// Purchase-flow updates for the one product; other product IDs never reach here.
enum PurchaseUpdate { purchased, pending, cancelled, alreadyOwned, error }

abstract interface class BillingGateway {
  /// OK only when Play says OK; acknowledges an unacknowledged purchase inside (FR-8).
  /// Never throws: a timeout or error is [OwnedNoAnswer].
  Future<OwnedQuery> queryOwned();

  /// Never throws.
  Future<Offer> loadOffer();

  /// Opens Google Play's own purchase sheet; passes no account or profile ID (FR-11). Never throws.
  Future<LaunchResult> launchPurchase();

  /// Never errors.
  Stream<PurchaseUpdate> get updates;

  void dispose();
}
