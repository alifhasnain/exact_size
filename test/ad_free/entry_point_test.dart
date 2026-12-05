import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FEAT-026-T14 (FR-17, FR-18): one way in. Exactly one navigation to the Remove-ads screen outside its
/// folder, in the privacy explainer; the purchase strings appear only in the ad-free folder and the
/// explainer's Ads section, so no other screen can offer the purchase.
const adFreeDir = 'lib/features/ad_free/';
const theEntry = 'lib/features/privacy/presentation/privacy_screen.dart';
const adFreeStringUsers = {'lib/features/ads/presentation/ads_section.dart'};

final _open = RegExp(r'RemoveAdsScreen\.open\(|RemoveAdsScreen\(');
final _strings =
    RegExp(r'\.adFree(Row|Title|Benefit|Buy|Restore|PayNote|AccountNote|Checking|Pending|Done|RestoreNone|Unavailable|Error)\b');

List<String> entryProblems(Map<String, String> files) {
  final out = <String>[];
  final opens = <String>[];
  for (final MapEntry(key: path, value: src) in files.entries) {
    if (path.startsWith(adFreeDir) || path.startsWith('lib/l10n/')) continue;
    final code = src.split('\n').map((l) => l.split('//').first).join('\n');
    opens.addAll(_open.allMatches(code).map((_) => path));
    if (_strings.hasMatch(code) && !adFreeStringUsers.contains(path)) {
      out.add('$path uses a Remove-ads string outside the ad-free folder and the Ads section (FEAT-026 FR-18).');
    }
  }
  if (opens.length != 1 || opens.single != theEntry) {
    out.add('The Remove-ads screen must be opened from exactly one place, $theEntry; found ${opens.isEmpty ? 'none' : opens.join(', ')} (FEAT-026 FR-18).');
  }
  return out;
}

Map<String, String> _tree() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };

void main() {
  test('one navigation to the Remove-ads screen, from the explainer only (FR-17, FR-18)', () {
    expect(entryProblems(_tree()), isEmpty);
  });

  test('self-tests: a second entry, a moved entry and a string elsewhere each fail', () {
    final tree = _tree();
    const export = 'lib/features/export/presentation/result_screen.dart';
    expect(entryProblems({...tree, export: '${tree[export]}\nvoid x(c) => RemoveAdsScreen.open(c);'}).single, contains('exactly one place'));
    expect(entryProblems({...tree, theEntry: tree[theEntry]!.replaceAll('RemoveAdsScreen.open(', 'x(')}).single, contains('found none'));
    expect(entryProblems({...tree, export: '${tree[export]}\nfinal s = l.adFreeBuy;'}).single, contains('Remove-ads string'));
  });
}
