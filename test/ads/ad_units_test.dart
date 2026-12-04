import 'package:exact_size/features/ads/data/ad_request.dart';
import 'package:exact_size/features/ads/data/ad_units.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() {
  const real = 'ca-app-pub-1111111111111111/2222222222'; // [PLACEHOLDER]-shaped, not a real unit

  test('ad unit rule: four combinations of build mode and ID (FR-37)', () {
    expect(adUnitValid(real, release: true), isTrue);
    expect(adUnitValid(sampleBannerId, release: true), isFalse, reason: 'Release build uses a test ad unit.');
    expect(adUnitValid(sampleBannerId, release: false), isTrue);
    expect(adUnitValid(real, release: false), isFalse, reason: 'Debug build uses a live ad unit (FEAT-025 FR-37).');
    expect(adUnitValid('', release: true), isFalse);
    expect(adUnitValid('[PLACEHOLDER]', release: true), isFalse);
  });

  test('banner ID: the release ID only in release, the sample otherwise', () {
    expect(bannerUnitId(release: true, releaseId: real), real);
    expect(bannerUnitId(release: false, releaseId: real), sampleBannerId);
    expect(bannerUnitId(), sampleBannerId, reason: 'tests run in debug mode');
  });

  test('the request carries only the non-personalised flag (FR-11, FR-22, CR-8)', () {
    final r = buildAdRequest();
    expect(r.nonPersonalizedAds, isTrue);
    expect(r.keywords, isNull);
    expect(r.contentUrl, isNull);
    expect(r.neighboringContentUrls, isNull);
    expect(r.extras, isNull);
    expect(r.mediationExtras, isNull);
    expect(r.httpTimeoutMillis, isNull);
  });

  test('audience policy: rating cap G, child and under-age tags unspecified (FR-11, FR-12, OQ-1 A)', () {
    final c = audiencePolicy();
    expect(c.maxAdContentRating, MaxAdContentRating.g);
    expect(c.ageRestrictedTreatment, isNull);
    expect(c.testDeviceIds, isNull);
  });
}
