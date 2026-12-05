import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FEAT-026-T07 (FR-1, FR-11, FR-19 to FR-21, FR-23, NFR-4, NFR-5): billing code stays in one folder,
/// the plugin and purchase secrets stay in one file, and no core feature depends on it.
const adFreeDir = 'lib/features/ad_free/';
const gatewayFile = 'lib/features/ad_free/data/play_billing_gateway.dart';

/// Files outside the folder that may import it: start-up, DI, and the explainer's single entry point.
const allowedImporters = {'lib/main.dart', 'lib/di/injection.config.dart', 'lib/features/privacy/presentation/privacy_screen.dart'};

/// The only thing the folder may import from the ads feature (PRD section 11).
const adsInterface = 'lib/features/ads/domain/ad_free.dart';

final _import = RegExp(r'''^\s*import\s+['"]([^'"]+)['"]''');
/// `signature` is checked only in the folder: presets use the word for signature photos.
final _secret = RegExp(r'\b(purchaseToken|orderId|originalJson)\b');
final _secretInFolder = RegExp(r'\bsignature\b');
final _banned = RegExp(r'\bconsume\w*|obfuscated\w*|Timer\.periodic|google_mobile_ads|url_launcher|webview|WebView|TextField|'
    r'\bprint\(|BEGIN PUBLIC KEY');

String _rel(String p) => p.replaceAll(r'\', '/');

String _resolve(String path, String target) {
  if (target.startsWith('package:exact_size/')) return 'lib/${target.substring('package:exact_size/'.length)}';
  if (target.startsWith('package:') || target.startsWith('dart:')) return target;
  return Uri.parse(path).resolve(target).path;
}

List<String> adFreeProblems(Map<String, String> files) {
  final out = <String>[];
  for (final MapEntry(key: path, value: src) in files.entries) {
    final inFolder = path.startsWith(adFreeDir);
    final lines = src.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final at = '$path:${i + 1}';
      final code = lines[i].split('//').first;
      if (_import.firstMatch(lines[i])?.group(1) case final target?) {
        final resolved = _resolve(path, target);
        if (target.startsWith('package:in_app_purchase') && path != gatewayFile) {
          out.add('$at imports the billing plugin outside $gatewayFile (FEAT-026 FR-24, ADR-009).');
        }
        if (!inFolder && resolved.startsWith(adFreeDir) && !allowedImporters.contains(path)) {
          out.add('$at imports ad-free code; core features must not depend on it (FEAT-026 FR-21).');
        }
        if (inFolder && resolved.startsWith('lib/features/') && !resolved.startsWith(adFreeDir) && resolved != adsInterface) {
          out.add('$at imports another feature; only $adsInterface is allowed (FEAT-026 PRD section 11).');
        }
        if (inFolder && _banned.hasMatch(target)) {
          out.add('$at uses ${_banned.firstMatch(target)!.group(0)}, which the ad-free folder must not use (FEAT-026 FR-19, FR-20).');
        }
        continue;
      }
      if ((_secret.hasMatch(code) || (inFolder && _secretInFolder.hasMatch(code))) && path != gatewayFile) {
        out.add('$at handles a purchase token, order ID, signature or receipt outside $gatewayFile (FEAT-026 FR-23).');
      }
      if (inFolder && _banned.hasMatch(code)) {
        out.add('$at uses ${_banned.firstMatch(code)!.group(0)}, which the ad-free folder must not use (FEAT-026 FR-1, FR-11, FR-19, FR-20, NFR-4).');
      }
    }
  }
  return out;
}

Map<String, String> _tree() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        _rel(f.path): f.readAsStringSync(),
    };

void main() {
  test('billing code is isolated in lib/features/ad_free/ (FR-1, FR-11, FR-19 to FR-21, FR-23)', () {
    final tree = _tree();
    expect(tree.keys, contains(gatewayFile));
    expect(adFreeProblems(tree), isEmpty);
  });

  test('self-tests: each planted violation fails with its message', () {
    final tree = _tree();
    String plant(String path, String line) {
      final found = adFreeProblems({...tree, path: '${tree[path] ?? ''}\n$line'});
      expect(found, hasLength(1), reason: '$path: $line\n${found.join('\n')}');
      return found.single;
    }

    const service = '${adFreeDir}data/ad_free_service.dart';
    expect(plant(service, "import 'package:in_app_purchase_android/billing_client_wrappers.dart';"), contains('FR-24'));
    expect(plant(service, 'final t = p.purchaseToken;'), contains('FR-23'));
    expect(plant('lib/features/crop/presentation/x.dart', 'final o = p.orderId;'), contains('FR-23'));
    expect(plant(service, 'final s = p.signature;'), contains('FR-23'));
    expect(plant(service, 'await c.consumeAsync(t);'), contains('FR-1'));
    expect(plant(gatewayFile, 'launchBillingFlow(product: id, obfuscatedProfileId: x);'), contains('obfuscated'));
    expect(plant(service, 'Timer.periodic(d, f);'), contains('Timer.periodic'));
    expect(plant(service, "print('x');"), contains('print('));
    expect(plant(service, 'const k = "-----BEGIN PUBLIC KEY-----";'), contains('BEGIN PUBLIC KEY'));
    expect(plant('${adFreeDir}presentation/x.dart', "import 'package:url_launcher/url_launcher.dart';"), contains('url_launcher'));
    expect(plant('${adFreeDir}presentation/x.dart', 'final f = TextField();'), contains('TextField'));
    expect(plant('lib/features/crop/presentation/x.dart', "import 'package:exact_size/features/ad_free/data/ad_free_service.dart';"),
        contains('FR-21'));
    expect(plant('lib/features/export/x.dart', "import '../ad_free/domain/billing_gateway.dart';"), contains('FR-21'));
    expect(plant(service, "import 'package:exact_size/features/ads/presentation/ads_section.dart';"), contains('section 11'));
    expect(plant(service, "import '../../pick/presentation/pick_screen.dart';"), contains('section 11'));
  });
}
