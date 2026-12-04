/// The ad request and audience settings, built from constants only (FEAT-025 FR-11, FR-12,
/// FR-21, FR-22). Neither function takes a parameter, so no feature data can reach the SDK.
library;

import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Non-personalised only (FR-11). The plugin sends the flag as an `npa=1` network extra (CR-8);
/// no keyword, content URL, neighbouring URL or other extra is set (FR-22).
AdRequest buildAdRequest() => const AdRequest(nonPersonalizedAds: true);

/// FR-12: the one place for audience settings. OQ-1 option A: general audience, so the child and
/// under-age tags stay unspecified; rating cap G (OQ-6 [Assumption]).
RequestConfiguration audiencePolicy() => RequestConfiguration(maxAdContentRating: MaxAdContentRating.g);
