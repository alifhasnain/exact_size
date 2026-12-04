import 'dart:convert';
import 'dart:io';

import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every key FEAT-008 adds (PRD section 8, design.md).
const feat008Keys = [
  'fitModeGroupLabel', 'fitModeFill', 'fitModeFillHint', 'fitModeFit', 'fitModeFitHint', 'fitBordersSides',
  'fitBordersTopBottom', 'fitFormRuleNote', 'fitPresetBackgroundNote', 'fitSmallConfirm', 'fitSameShape',
  'fitCropAreaLabel', 'fitModeSelectedFill', 'fitModeSelectedFit', 'noticeFitBorders',
];

/// FR-26: no claim that the file is compliant, accepted, approved, official,
/// guaranteed or form-ready. FR-28: no "padding" (that word is FEAT-004's byte filler).
final _banned = RegExp(r'accept|approv|\bpass|valid|guarantee|safe to upload|compliant|certified|official|form-ready|padding',
    caseSensitive: false);

List<String> bannedHits(Map<String, String> texts) => [
      for (final e in texts.entries)
        for (final m in _banned.allMatches(e.value)) '${e.key}: ${m.group(0)}',
    ];

/// FEAT-008-T11 (FR-26, FR-28, FR-31, FR-32, AC-10.2), English.
void main() {
  final arb = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
  final l = lookupAppLocalizations(const Locale('en'));

  test('every FEAT-008 key exists with a description, and none makes a claim or says "padding"', () {
    final texts = {for (final k in feat008Keys) k: arb[k] as String};
    for (final k in feat008Keys) {
      expect((arb['@$k'] as Map)['description'], isNotEmpty, reason: k);
    }
    expect(bannedHits(texts), isEmpty);
    expect(bannedHits({'fitFormRuleNote': 'Your file is approved.'}), isNotEmpty, reason: 'planted "approved"');
    expect(bannedHits({'fitBordersSides': 'White padding will be added at the sides.'}), isNotEmpty,
        reason: 'planted "padding" in a border key');
  });

  test('numbers are ICU placeholders, never concatenated (FR-32)', () {
    expect(l.fitBordersSides('8%'), 'White borders will be added at the sides. Your image fills 8% of the picture.');
    expect(l.fitBordersTopBottom('75%'), contains('top and bottom'));
    expect(l.fitSmallConfirm('8%'), 'Your image will fill only 8% of the picture and may be hard to see.');
    expect(l.fitCropAreaLabel('300', '300'), 'Whole image shown in a 300 × 300 px picture, with white borders.');
    for (final k in feat008Keys) {
      final v = arb[k] as String;
      final ph = ((arb['@$k'] as Map)['placeholders'] as Map?)?.keys.toSet() ?? <String>{};
      expect(RegExp(r'\{(\w+)\}').allMatches(v).map((m) => m.group(1)).toSet(), ph, reason: k);
      expect(v, isNot(matches(RegExp(r'\d'))), reason: '$k: numbers come only from placeholders');
    }
  });

  test('border axis words are physical, not start or end (FR-32)', () {
    for (final k in ['fitBordersSides', 'fitBordersTopBottom']) {
      expect(arb[k] as String, isNot(matches(RegExp(r'\b(start|end|leading|trailing)\b'))), reason: k);
    }
  });

  test('all six locales have every FEAT-008 key with the English placeholders and no bidi marks (T12, FR-32)', () {
    Set<String> ph(String v) => RegExp(r'\{(\w+)\}').allMatches(v).map((m) => m.group(1)!).toSet();
    for (final lang in ['es', 'pt', 'hi', 'id', 'ar']) {
      final t = jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;
      for (final k in feat008Keys) {
        final v = t[k] as String?;
        expect(v, isNotNull, reason: '$lang $k');
        expect(ph(v!), ph(arb[k] as String), reason: '$lang $k');
        expect(v, isNot(matches(RegExp('[\u200e\u200f\u2066-\u2069]'))), reason: '$lang $k');
      }
    }
  });

  test('labels are the accepted design wording (OQ-8)', () {
    expect((l.fitModeFill, l.fitModeFit), ('Fill', 'Fit'));
    expect(l.fitSmallConfirm('8%'), isNot(contains('?')), reason: 'a statement: the dialog asks once');
  });
}
