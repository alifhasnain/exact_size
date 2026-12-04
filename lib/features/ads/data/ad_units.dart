/// Ad unit IDs per build mode and the validity rule (FEAT-025 FR-37, tech section 7.3).
library;

import 'package:flutter/foundation.dart' show kReleaseMode;

/// Google's published sample IDs share this prefix (FEAT-025-T01 V6).
const samplePrefix = 'ca-app-pub-3940256099942544';

/// Google's published sample adaptive banner; debug and profile builds use only this.
const sampleBannerId = '$samplePrefix/9214589741';

/// Release banner ID from the git-ignored `ads.env.json` (`--dart-define-from-file`) or a CI
/// repository variable; never in code or docs.
const _releaseBannerId = String.fromEnvironment('EXACTSIZE_ADS_BANNER_ID');

/// The banner unit for this build: the release ID only in release builds.
String bannerUnitId({bool release = kReleaseMode, String releaseId = _releaseBannerId}) =>
    release ? releaseId : sampleBannerId;

/// FR-37: release must use a real ID, debug and profile must use the sample.
bool adUnitValid(String id, {bool release = kReleaseMode}) => release
    ? RegExp(r'^ca-app-pub-\d+/\d+$').hasMatch(id) && !id.startsWith(samplePrefix)
    : id.startsWith(samplePrefix);
