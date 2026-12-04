/// Read-only ad-free entitlement owned by FEAT-026 (FEAT-025 FR-26 to FR-28).
library;

/// `unknown` fails closed: no consent request, no SDK start, no ad (FR-27).
enum AdFreeState { unknown, notAdFree, adFree }

/// FEAT-026 registers its implementation; FEAT-025 only reads it and never writes.
abstract interface class AdFreeEntitlement {
  /// Never throws; served from FEAT-026's local cache, offline too.
  AdFreeState get current;

  /// Never errors; FEAT-025 maps an error to [AdFreeState.unknown] (FR-28).
  Stream<AdFreeState> get changes;
}

/// Default until FEAT-026 is integrated, and for tests (FR-26).
class AlwaysNotAdFree implements AdFreeEntitlement {
  const AlwaysNotAdFree();

  @override
  AdFreeState get current => AdFreeState.notAdFree;

  @override
  Stream<AdFreeState> get changes => const Stream<AdFreeState>.empty();
}
