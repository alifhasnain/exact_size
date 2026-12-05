import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:injectable/injectable.dart';

import '../domain/ad_free.dart';

/// Debug-only entitlement override for the network capture states S5 and S6 (FEAT-025 OQ-T4):
/// `--dart-define=EXACTSIZE_ADS_ENTITLEMENT=adFree` or `=unknown`. Ignored in release builds.
const _entitlementOverride = String.fromEnvironment('EXACTSIZE_ADS_ENTITLEMENT');

/// FEAT-025 registrations (ADR-001 v1.1). FEAT-026 supplies the store entitlement by name.
@module
abstract class AdsModule {
  @lazySingleton
  AdFreeEntitlement adFreeEntitlement(@Named('store') AdFreeEntitlement store) =>
      entitlementFor(release: kReleaseMode, override: _entitlementOverride, store: store);
}

/// FEAT-026's [store] entitlement, unless a debug build names another state (FR-26, OQ-T4; FEAT-026 OQ-T3).
AdFreeEntitlement entitlementFor({required bool release, required String override, required AdFreeEntitlement store}) {
  if (release) return store;
  final state = AdFreeState.values.where((s) => s.name == override).firstOrNull;
  return state == null ? store : FixedAdFree(state);
}

/// A fixed entitlement, for debug overrides and tests.
class FixedAdFree implements AdFreeEntitlement {
  const FixedAdFree(this.current);

  @override
  final AdFreeState current;

  @override
  Stream<AdFreeState> get changes => const Stream<AdFreeState>.empty();
}
