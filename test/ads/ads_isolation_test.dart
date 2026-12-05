import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FEAT-025-T13 (FR-19, FR-22, FR-24, FR-30, NFR-7, tech sections 7.2 and 8.1): all ad code stays in
/// lib/features/ads/, reads no feature data, uses only the banner format and logs only enums.
const adsDir = 'lib/features/ads/';

/// Files outside the ads folder that may import it (the pick slot, the explainer, DI).
const allowedImporters = {
  'lib/di/injection.config.dart',
  'lib/features/pick/presentation/pick_screen.dart',
  'lib/features/pick/presentation/pick_view.dart',
  'lib/features/privacy/presentation/privacy_screen.dart',
};

/// FEAT-026 (PRD section 11): the ad-free folder may import the entitlement interface and nothing else from ads.
const adFreeDir = 'lib/features/ad_free/';
const adFreeAllowed = {'package:exact_size/features/ads/domain/ad_free.dart', 'lib/features/ads/domain/ad_free.dart'};

/// Package imports allowed in the ads folder, and where. `null`: any ads file.
const allowedPackages = <String, Set<String>?>{
  'flutter': null,
  'flutter_riverpod': null,
  'material_ui': null,
  'injectable': null,
  'google_mobile_ads': {'lib/features/ads/data/gma_ads_platform.dart', 'lib/features/ads/data/ad_request.dart'},
  'url_launcher': {'lib/features/ads/presentation/ads_section.dart'},
  'jni': {'lib/features/ads/data/tcf_reader.dart'},
  'jni_flutter': {'lib/features/ads/data/tcf_reader.dart'},
};

final _import = RegExp(r'''^\s*import\s+['"]([^'"]+)['"]''');
final _banned = RegExp(r'\b(InterstitialAd|AppOpenAd|RewardedAd|RewardedInterstitialAd|NativeAd|Locale|localeName|'
    r'TelephonyManager|Geolocator|LocationManager|WebView|Clipboard)\b|\bprint\(|firebase|analytics|crashlytics');

String _rel(String p) => p.replaceAll(r'\', '/');

/// Problems for a set of files (`path: source`), so the self-tests can plant violations.
List<String> isolationProblems(Map<String, String> files) {
  final out = <String>[];
  for (final MapEntry(key: path, value: src) in files.entries) {
    final inAds = path.startsWith(adsDir);
    final lines = src.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final at = '$path:${i + 1}';
      final m = _import.firstMatch(line);
      if (m != null) {
        final target = m.group(1)!;
        if (!inAds) {
          final resolved = target.startsWith('package:') || target.startsWith('dart:') ? target : Uri.parse(path).resolve(target).path;
          final adFreeOk = path.startsWith(adFreeDir) && adFreeAllowed.contains(resolved);
          if (resolved.contains('features/ads/') && !allowedImporters.contains(path) && !adFreeOk) {
            out.add('$at imports ad code from outside the reviewed importers (FEAT-025 FR-24).');
          }
          continue;
        }
        if (target.startsWith('package:')) {
          final pkg = target.substring(8).split('/').first;
          if (pkg == 'exact_size' || !allowedPackages.containsKey(pkg)) {
            out.add('$at lets ad code read feature data (FEAT-025 FR-22).');
          } else if (allowedPackages[pkg] case final only? when !only.contains(path)) {
            out.add('$at imports $pkg outside its one reviewed file (FEAT-025 FR-24).');
          }
        } else if (target.startsWith('dart:')) {
          if (target != 'dart:async') out.add('$at imports $target (FEAT-025 FR-22, NFR-6).');
        } else {
          final resolved = Uri.parse(path).resolve(target).path;
          if (!resolved.startsWith(adsDir) && !{'lib/di/injection.dart', 'lib/l10n/app_localizations.dart'}.contains(resolved)) {
            out.add('$at lets ad code read feature data (FEAT-025 FR-22).');
          }
        }
        continue;
      }
      if (!inAds) continue;
      final code = line.split('//').first;
      if (_banned.hasMatch(code)) out.add('$at uses a banned ad format, identifier or SDK (FEAT-025 FR-19, FR-22).');
      if (code.contains('debugPrint') && path != '${adsDir}data/ads_outcome_log.dart') {
        out.add('$at logs outside the enum-only ads log (FEAT-025 FR-30).');
      }
      if (RegExp(r'\b(AdRequest|RequestConfiguration)\(').hasMatch(code) && path != '${adsDir}data/ad_request.dart') {
        out.add('Ad request carries fields built outside ad_request.dart: $at (FEAT-025 FR-22).');
      }
    }
    if (inAds && RegExp(r"fromEnvironment\('EXACTSIZE_(UMP|ADS_ENTITLEMENT)").hasMatch(src) && !src.contains('kReleaseMode')) {
      out.add('$path reads a debug-only setting without a kReleaseMode guard (FEAT-025 OQ-T4).');
    }
  }
  return out;
}

Map<String, String> _tree() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        _rel(f.path): f.readAsStringSync(),
    };

void main() {
  test('ad code is isolated in lib/features/ads/ (FR-19, FR-22, FR-24, FR-30)', () {
    final tree = _tree();
    expect(tree.keys.where((k) => k.startsWith(adsDir)), isNotEmpty);
    expect(isolationProblems(tree), isEmpty);
  });

  test('self-tests: each planted violation fails with its message', () {
    final tree = _tree();
    String plant(String path, String line) {
      final copy = {...tree, path: '${tree[path] ?? ''}\n$line'};
      final found = isolationProblems(copy);
      expect(found, hasLength(1), reason: '$path: $line\n${found.join('\n')}');
      return found.single;
    }

    const ads = '${adsDir}data/ads_platform.dart';
    expect(plant(ads, "import '../../compression/domain/compression_result.dart';"), contains('FR-22'));
    expect(plant(ads, "import 'package:exact_size/features/crop/domain/crop_types.dart';"), contains('FR-22'));
    expect(plant(ads, "import 'package:google_mobile_ads/google_mobile_ads.dart';"), contains('FR-24'));
    expect(plant(ads, "import 'dart:io';"), contains('FR-22'));
    // FEAT-026-T07: the ads folder imports nothing from ad_free (the store entitlement arrives by DI name).
    expect(plant(ads, "import 'package:exact_size/features/ad_free/data/ad_free_service.dart';"), contains('FR-22'));
    expect(plant('${adsDir}presentation/ads_section.dart', "import '../../ad_free/presentation/remove_ads_screen.dart';"), contains('FR-22'));
    expect(plant(ads, 'final x = InterstitialAd;'), contains('FR-19'));
    expect(plant(ads, 'final l = Locale("en");'), contains('FR-22'));
    expect(plant(ads, "debugPrint('x');"), contains('FR-30'));
    expect(plant(ads, 'final r = AdRequest(keywords: []);'), contains('FR-22'));
    expect(plant('lib/features/crop/presentation/x.dart', "import '../../ads/presentation/ads_controller.dart';"), contains('FR-24'));
    const adFree = '${adFreeDir}data/x.dart';
    expect(isolationProblems({adFree: "import 'package:exact_size/features/ads/domain/ad_free.dart';"}), isEmpty);
    expect(plant(adFree, "import 'package:exact_size/features/ads/presentation/ads_section.dart';"), contains('FR-24'));
    expect(plant(adFree, "import '../../ads/data/ads_module.dart';"), contains('FR-24'));
    expect(plant('${adsDir}data/x.dart', "const g = String.fromEnvironment('EXACTSIZE_UMP_GEO');"), contains('OQ-T4'));
  });
}
