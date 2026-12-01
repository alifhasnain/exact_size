import 'dart:convert';
import 'dart:io';

import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:exact_size/features/compression/presentation/outcome_messages.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every key FEAT-015 adds (FR-18 banned-phrase scope).
const feat015Keys = [
  'noticeQualityLowered', 'noticeFormatChanged', 'outcomeTooDegradedWithSize', 'outcomeTooDegraded',
  'outcomeCantReachRangeNoSize', 'outcomeCantReachMaxNoSize', 'outcomeNoFitNarrow', 'suggestJpeg',
  'suggestJpegCaveat', 'suggestJpegTransparent', 'suggestJpegLowerQuality', 'suggestFill', 'suggestFillCaveat',
  'suggestTipPhoto', 'suggestNoneLeft', 'suggestChecking', 'suggestReady', 'actionEditTarget', 'editTargetSmaller',
  'editTargetLarger',
];

/// FR-18 plus the FEAT-008 list. A condition such as "only if your form
/// accepts JPEG" is allowed by exact key only.
final _banned = RegExp(r'accept|approv|\bpass|valid|guarantee|safe to upload|compliant|certified|official',
    caseSensitive: false);
const _allowed = {'suggestJpegCaveat': 'accept'};

List<String> bannedHits(Map<String, String> texts) => [
      for (final e in texts.entries)
        for (final m in _banned.allMatches(e.value))
          if (_allowed[e.key] == null || !m.group(0)!.toLowerCase().startsWith(_allowed[e.key]!)) '${e.key}: ${m.group(0)}',
    ];

String strip(String s) => s.replaceAll(RegExp('[\u2068\u2069]'), '');

/// FEAT-015-T13 (FR-3, FR-8, FR-9, FR-13, FR-18, AC-1.2, AC-1.5, AC-5.4).
void main() {
  final m = OutcomeMessages(lookupAppLocalizations(const Locale('en')));
  final arb = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;

  test('every FEAT-015 key exists with a description, and none makes an acceptance claim', () {
    final texts = {for (final k in feat015Keys) k: arb[k] as String};
    for (final k in feat015Keys) {
      expect((arb['@$k'] as Map)['description'], isNotEmpty, reason: k);
    }
    expect(bannedHits(texts), isEmpty);
    expect(bannedHits({'planted': 'Your file will be accepted.'}), isNotEmpty);
    expect(bannedHits({'suggestJpegCaveat': 'This is a valid file.'}), isNotEmpty, reason: 'only "accept" is allowed there');
  });

  test('TOO_DEGRADED differs from ABOVE_MAX and says the app chose not to make it (AC-1.2)', () {
    const td = CompressionFailure(reason: Reason.tooDegraded, closestBytes: 61300, direction: Direction.tooBig);
    const am = CompressionFailure(reason: Reason.aboveMax, closestBytes: 61300, direction: Direction.tooBig);
    final a = strip(m.failure(td, minKb: 20, maxKb: 50).message), b = strip(m.failure(am, minKb: 20, maxKb: 50).message);
    expect(a, isNot(b));
    expect(a, "To fit 20–50 KB this picture would need very low quality, so we didn't make it. "
        "The smallest we'd make is about 61.3 KB.");
    expect(strip(m.failure(td, minKb: null, maxKb: 50).message), startsWith('To fit 50 KB '));
  });

  test('a null closestBytes never prints "0 KB" (AC-1.5)', () {
    for (final reason in [Reason.tooDegraded, Reason.aboveMax, Reason.belowMin, Reason.pngAboveMax, Reason.noFit]) {
      for (final minKb in [null, 20]) {
        final text = strip(m.failure(CompressionFailure(reason: reason), minKb: minKb, maxKb: 50).message);
        expect(text, isNot(matches(RegExp(r'(^|[^0-9.,])0 KB'))), reason: '$reason $minKb');
        expect(text, isNot(contains('Closest')), reason: '$reason $minKb');
      }
    }
  });

  test('sizes round away from the target as FEAT-006 FR-6 does', () {
    const big = CompressionFailure(reason: Reason.aboveMax, closestBytes: 50001, direction: Direction.tooBig);
    const small = CompressionFailure(reason: Reason.belowMin, closestBytes: 20000, direction: Direction.tooSmall);
    expect(strip(m.failure(big, minKb: null, maxKb: 50).message), contains('50.1 KB'));
    expect(strip(m.failure(small, minKb: 20, maxKb: 50).message), contains('19.5 KB'));
    const narrow = CompressionFailure(reason: Reason.noFit, closestBytes: 50001, direction: Direction.tooBig);
    expect(strip(m.failure(narrow, minKb: 49, maxKb: 50).message), contains('very narrow'));
  });

  test('item labels and caveats carry no number (FR-8, FR-9, FR-13)', () {
    final j = m.suggestion(const SuggestionItem(SuggestionKind.formatJpeg, transparencyLost: true, lowerQuality: true));
    expect(j.label, 'Make a JPEG instead');
    expect(j.caveats, ['Only if your form accepts JPEG.', 'Transparent areas become white.', 'The JPEG will be at lower quality.']);
    expect(m.suggestion(const SuggestionItem(SuggestionKind.formatJpeg)).caveats, hasLength(1));
    expect(m.suggestion(const SuggestionItem(SuggestionKind.modeFill)).caveats, ['It may help. Fill crops the edges.']);
    expect(m.suggestion(const SuggestionItem(SuggestionKind.tipPhoto)).caveats, isEmpty);
    expect(m.editTargetInfo(Direction.tooBig), contains('smaller picture size'));
    expect(m.editTargetInfo(Direction.tooSmall), contains('larger picture size'));
    for (final t in [j.label, ...j.caveats, m.editTargetInfo(Direction.tooBig)!, m.checkingOptions, m.noneLeft]) {
      expect(t, isNot(matches(RegExp('[0-9]'))), reason: t);
    }
    expect(strip(m.suggestionsReady(2)), 'Things to try: 2.');
  });
}
