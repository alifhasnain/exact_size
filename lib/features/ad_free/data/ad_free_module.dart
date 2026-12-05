import 'package:injectable/injectable.dart';

import '../../ads/domain/ad_free.dart';
import 'ad_free_service.dart';
import 'play_billing_gateway.dart';

/// FEAT-026 registrations (tech section 2.1). The ads feature receives the store entitlement by
/// name, so it imports nothing from this folder.
@module
abstract class AdFreeModule {
  @lazySingleton
  AdFreeService get adFreeService => AdFreeService(gateway: PlayBillingGateway.new);

  @lazySingleton
  @Named('store')
  AdFreeEntitlement storeEntitlement(AdFreeService service) => service;
}
