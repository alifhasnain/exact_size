import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FEAT-010-T07 (FR-8, NFR-4): no language may still say ExactSize does not set DPI, since it now
/// writes the form's DPI into the file. The six old endings are pinned here.
const _oldEndings = {
  'en': 'ExactSize does not set DPI.',
  'es': 'ExactSize no ajusta los DPI.',
  'pt': 'O ExactSize não ajusta o DPI.',
  'id': 'ExactSize tidak menetapkan DPI.',
  'hi': 'ExactSize DPI सेट नहीं करता।',
  'ar': 'لا يضبط ExactSize قيمة DPI.',
};

const _newKeys = ['targetMoreOptions', 'targetLabelDpi', 'targetDpiHelper', 'targetDpiOutOfRange', 'targetDpiNotWhole'];

Map<String, Object?> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, Object?>;

List<String> oldSentenceProblems(Map<String, Map<String, Object?>> arbs) => [
      for (final MapEntry(key: locale, value: old) in _oldEndings.entries)
        if ((arbs[locale]!['presetNoteDpi'] as String).contains(old)) '$locale still says "$old"',
    ];

void main() {
  final arbs = {for (final l in _oldEndings.keys) l: _arb(l)};

  test('no locale keeps the old "does not set DPI" sentence', () {
    expect(oldSentenceProblems(arbs), isEmpty);
  });

  test('self-test: a locale with its old sentence fails', () {
    final planted = {...arbs, 'hi': {...arbs['hi']!, 'presetNoteDpi': 'यह फ़ॉर्म {dpi} DPI भी माँगता है। ${_oldEndings['hi']}'}};
    expect(oldSentenceProblems(planted).single, startsWith('hi '));
  });

  test('every locale has the DPI keys translated, DPI kept, digits 0-9 only (NFR-4)', () {
    final en = arbs['en']!;
    for (final MapEntry(key: locale, value: arb) in arbs.entries.where((e) => e.key != 'en')) {
      for (final k in [..._newKeys, 'presetNoteDpi']) {
        final text = arb[k] as String?;
        expect(text, isNotNull, reason: '$locale $k');
        expect(text, isNot(en[k]), reason: '$locale $k is still English');
        if (k != 'targetMoreOptions' && k != 'targetDpiHelper') expect(text, contains('DPI'), reason: '$locale $k');
        expect(RegExp('[٠-٩۰-۹०-९]').hasMatch(text!), isFalse, reason: '$locale $k');
      }
    }
  });
}
