import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:injectable/injectable.dart';

import '../domain/ad_free.dart';

/// Debug-only entitlement override for the network capture states S5 and S6 (FEAT-025 OQ-T4):
/// `--dart-define=EXACTSIZE_ADS_ENTITLEMENT=adFree` or `=unknown`. Ignored in release builds.
const _entitlementOverride = String.fromEnvironment('EXACTSIZE_ADS_ENTITLEMENT');

/// FEAT-025 registrations (ADR-001 v1.1). FEAT-026 replaces the default entitlement with its own.
@module
abstract class AdsModule {
  @lazySingleton
  AdFreeEntitlement get adFreeEntitlement => entitlementFor(release: kReleaseMode, override: _entitlementOverride);
}

/// [AlwaysNotAdFree] unless a debug override names another state (FR-26, OQ-T4).
AdFreeEntitlement entitlementFor({required bool release, required String override}) {
  if (release) return const AlwaysNotAdFree();
  final state = AdFreeState.values.where((s) => s.name == override).firstOrNull;
  return state == null ? const AlwaysNotAdFree() : FixedAdFree(state);
}

/// A fixed entitlement, for debug overrides and tests.
class FixedAdFree implements AdFreeEntitlement {
  const FixedAdFree(this.current);

  @override
  final AdFreeState current;

  @override
  Stream<AdFreeState> get changes => const Stream<AdFreeState>.empty();
}
