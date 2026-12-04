import 'package:exact_size/features/ads/data/ads_platform.dart';
import 'package:exact_size/features/ads/data/consent_mapping.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/ads/domain/ad_gate.dart';
import 'package:exact_size/features/ads/domain/ad_placement.dart';
import 'package:exact_size/features/ads/domain/consent_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mayRequestAd: full truth table, true only for notAdFree + obtained|notRequired + all flags (FR-1, FR-27)', () {
    var trueRows = 0;
    for (final e in AdFreeState.values) {
      for (final c in ConsentState.values) {
        for (var bits = 0; bits < 16; bits++) {
          final flags = [for (var i = 0; i < 4; i++) bits & (1 << i) != 0];
          final got = mayRequestAd(
            entitlement: e,
            consent: c,
            sdkReady: flags[0],
            placementActive: flags[1],
            cooledDown: flags[2],
            idsValid: flags[3],
          );
          final want = e == AdFreeState.notAdFree &&
              (c == ConsentState.obtained || c == ConsentState.notRequired) &&
              flags.every((f) => f);
          expect(got, want, reason: '$e $c $flags');
          if (got) trueRows++;
        }
      }
    }
    expect(trueRows, 2);
  });

  test('unknown, required and refused consent never allow ads (FR-4, fail closed)', () {
    expect(ConsentState.values.where((c) => c.allowsAds), {ConsentState.obtained, ConsentState.notRequired});
  });

  test('AlwaysNotAdFree reports notAdFree and an empty change stream (FR-26)', () async {
    const e = AlwaysNotAdFree();
    expect(e.current, AdFreeState.notAdFree);
    expect(await e.changes.toList(), isEmpty);
  });

  test('AdFreeState has exactly the three FR-26 values', () {
    expect(AdFreeState.values, [AdFreeState.unknown, AdFreeState.notAdFree, AdFreeState.adFree]);
  });

  test('consent mapping, tech section 5.2 rows (FR-1, FR-4, CR-1)', () {
    const granted = (gdprApplies: 1, purposeConsents: '11111111111');
    const denied = (gdprApplies: 1, purposeConsents: '00000000000');
    const noPurposes = (gdprApplies: 1, purposeConsents: null);
    const outside = (gdprApplies: 0, purposeConsents: null);
    // 1. unknown (update failed, nothing cached)
    expect(mapConsent(CmpStatus.unknown, granted), ConsentState.unknown);
    // 2. not required
    expect(mapConsent(CmpStatus.notRequired, null), ConsentState.notRequired);
    // 3. required
    expect(mapConsent(CmpStatus.required, granted), ConsentState.required);
    // 4. obtained, GDPR does not apply
    expect(mapConsent(CmpStatus.obtained, outside), ConsentState.obtained);
    // 5. obtained, GDPR applies, purpose 1 granted
    expect(mapConsent(CmpStatus.obtained, granted), ConsentState.obtained);
    // 6. obtained, GDPR applies, purpose 1 refused, key missing, or signal unreadable: fail closed
    expect(mapConsent(CmpStatus.obtained, denied), ConsentState.refused);
    expect(mapConsent(CmpStatus.obtained, noPurposes), ConsentState.refused);
    expect(mapConsent(CmpStatus.obtained, (gdprApplies: 1, purposeConsents: '')), ConsentState.refused);
    expect(mapConsent(CmpStatus.obtained, null), ConsentState.refused);
  });

  test('placement list is the reviewed set (FR-14, OQ-3 P1)', () {
    const reviewed = {'pick'};
    for (final p in AdPlacement.values) {
      expect(reviewed, contains(p.name),
          reason: 'Ad placement ${p.name} or screen [FILE] is not on the reviewed list (FEAT-025 FR-14).');
    }
    expect(AdPlacement.values.map((p) => p.name).toSet(), reviewed);
  });
}
