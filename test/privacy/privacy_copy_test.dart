import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// FEAT-016-T08 (FR-3, FR-5, FR-6, FR-7, FR-15, NFR-7): privacy copy never overclaims, every
/// explainer part names its register IDs, and no other string talks about the network.
/// FEAT-018-T08 (FR-11, AC-6.2): the saved-file sentence, its banned phrases and the C11 rule.
const locales = ['en', 'es', 'pt', 'hi', 'id', 'ar'];

/// FR-5: phrases that would overclaim (checked case-insensitively in the English privacy strings).
const bannedPhrases = [
  'never leaves', 'no data collected', '100%', 'secure', 'encrypted', 'anonymous', 'GPS', 'location removed',
  'compliant', 'certified', 'GDPR', 'PCI', 'Bangladesh Bank',
  'no metadata', 'metadata removed', 'untraceable', 'stripped', // FEAT-018 PRD section 10
];

/// Latin tokens that survive translation, checked in every locale.
const latinTokens = ['100%', 'GPS', 'GDPR', 'PCI'];

/// FR-15: the only keys that may talk about the network.
const connectivityKeys = {'pickSourceUnavailable', 'privacyOffline', 'privacyOfflineTitle'};
final connectivityWords = RegExp(r'internet|connect|network|offline|online', caseSensitive: false);

bool isPrivacyKey(String key) =>
    key.startsWith('privacy') || key.startsWith('ads') || key.startsWith('adFree') || key == 'pickPrivacyNote' || key == 'exportPrivacy';

/// FEAT-026 FR-25, FR-30: the Remove-ads keys; the claim-bearing ones and their register IDs.
bool isAdFreeKey(String key) => key.startsWith('adFree');
const adFreeClaims = {'adFreeBenefit': 'C16', 'adFreeDone': 'C16', 'adFreePayNote': 'C17'};

/// FR-30: the purchase unlocks ad removal only; FR-18: no urgency, scarcity or guilt.
final adFreeOverpromise = RegExp(r'premium|pro|unlock|feature|bonus|forever|lifetime|limited|today only|hurry|last chance|support us|'
    r'secure|safe', caseSensitive: false);

/// FEAT-025 (FEAT-016 2.0 F6): the Ads section of the explainer has its own 50-word cap.
bool isAdsKey(String key) => key.startsWith('ads') || key.startsWith('privacyAds');
const adsWordCap = 50;

/// Explainer body keys: the six parts (FR-3). FEAT-018's privacyFileDetails is shown inside part (d)
/// and counted there.
bool isPartBody(String key) =>
    key.startsWith('privacy') && !key.endsWith('Title') && key != 'privacyEntry' && key != 'privacyFileDetails' && !isAdsKey(key);

/// FEAT-018 AC-6.2: English strings that talk about file details must cite register claim C11.
final metadataWords = RegExp(r'metadata|exif|location|time taken|camera model', caseSensitive: false);

List<String> metadataClaimProblems(Map<String, Object?> arb) => [
      for (final MapEntry(:key, :value) in values(arb).entries)
        if (metadataWords.hasMatch(value) &&
            !RegExp(r'\bC11\b').hasMatch(((arb['@$key'] as Map?)?['description'] as String?) ?? ''))
          'String $key makes a metadata claim without a register ID.',
    ];

Map<String, Object?> arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync()) as Map<String, Object?>;

Map<String, String> values(Map<String, Object?> arb) => {
      for (final MapEntry(:key, :value) in arb.entries)
        if (!key.startsWith('@') && value is String) key: value,
    };

List<String> bannedClaims(Map<String, String> strings) => [
      for (final MapEntry(:key, :value) in strings.entries)
        if (isPrivacyKey(key))
          for (final phrase in bannedPhrases)
            if (value.toLowerCase().contains(phrase.toLowerCase()))
              '$key: Privacy copy contains a banned claim: $phrase. Scope it to ExactSize or remove it (FEAT-016 FR-5).',
    ];

List<String> keyRuleProblems(Map<String, Object?> arb) {
  final problems = <String>[];
  for (final MapEntry(:key, :value) in values(arb).entries) {
    // F9: a literal vendor name ("Google") is text, not a placeholder; `{` is still refused.
    if (key.startsWith('ads') && value.contains('{')) problems.add('Privacy key $key is missing an ID, has a placeholder, or lacks a translation.');
    if (!key.startsWith('privacy')) continue;
    final description = ((arb['@$key'] as Map?)?['description'] as String?) ?? '';
    final needsId = key != 'privacyEntry' && key != 'privacyTitle';
    if ((needsId && !RegExp(r'\bC\d+\b').hasMatch(description)) || value.contains('{')) {
      problems.add('Privacy key $key is missing an ID, has a placeholder, or lacks a translation.');
    }
  }
  return problems;
}

List<String> metadataWordsHit(Map<String, String> strings) =>
    [for (final MapEntry(:key, :value) in strings.entries) if (metadataWords.hasMatch(value)) key];

List<String> connectivityTalk(Map<String, String> strings) => [
      for (final MapEntry(:key, :value) in strings.entries)
        if (!connectivityKeys.contains(key) && connectivityWords.hasMatch(value))
          '$key talks about the network ("$value"); ExactSize never needs a connection (FEAT-016 FR-15).',
    ];

List<String> sentences(String text) =>
    text.split(RegExp(r'(?<=[.!?])\s+')).where((s) => s.trim().isNotEmpty).toList();

int words(String text) => text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

/// FEAT-025 F6: sentence and section caps for the ads strings.
List<String> adsCopyProblems(Map<String, String> strings) => [
      if (words(strings['privacyAds'] ?? '') > adsWordCap) 'privacyAds is over $adsWordCap words (FEAT-016 F6).',
      for (final MapEntry(:key, :value) in strings.entries)
        if (isAdsKey(key))
          for (final s in sentences(value))
            if (words(s) > 20) '$key has a sentence over 20 words (FEAT-016 FR-3).',
    ];

void main() {
  final en = arb('en');
  final english = values(en);

  test('English privacy strings contain no banned claim (FR-5, FR-7)', () {
    expect(english.keys, containsAll(['pickPrivacyNote', 'exportPrivacy', 'privacyOnPhone']));
    expect(bannedClaims(english), isEmpty);
  });

  test('Latin tokens of the banned list appear in no locale\'s privacy strings (FR-5)', () {
    for (final locale in locales) {
      final hits = [
        for (final MapEntry(:key, :value) in values(arb(locale)).entries)
          if (isPrivacyKey(key))
            for (final t in latinTokens)
              if (value.contains(t)) '$locale $key: $t',
      ];
      expect(hits, isEmpty, reason: locale);
    }
  });

  test('every explainer key names its register IDs and has no placeholder (FR-6, NFR-7)', () {
    expect(keyRuleProblems(en), isEmpty);
  });

  test('every claim ID cited by a string has a row in claims.md (NFR-7, FEAT-025-T22)', () {
    final register = File('docs/features/FEAT-016-on-device-privacy/claims.md').readAsStringSync();
    final rows = {for (final m in RegExp(r'^\| (C\d+) \|', multiLine: true).allMatches(register)) m.group(1)};
    final cited = {
      for (final MapEntry(:key, :value) in en.entries)
        if (key.startsWith('@') && value is Map && value['description'] is String)
          for (final m in RegExp(r'\bC\d+\b').allMatches(value['description'] as String)) m.group(0),
    };
    expect(cited, containsAll(['C12', 'C14', 'C15', 'C16', 'C17']));
    expect(cited.difference(rows), isEmpty);
  });

  test('every locale has every privacy, ads and Remove-ads key, translated (FR-6, FEAT-016-T16, FEAT-025-T21, FEAT-026-T16)', () {
    final keys = [
      for (final k in english.keys)
        if (k.startsWith('privacy') || k == 'pickPrivacyNote' || isAdsKey(k) || isAdFreeKey(k)) k
    ];
    expect(keys.where((k) => !isAdsKey(k) && !isAdFreeKey(k)), hasLength(16));
    expect(keys.where(isAdsKey), hasLength(8));
    expect(keys.where(isAdFreeKey), hasLength(13));
    for (final locale in locales.where((l) => l != 'en')) {
      final strings = values(arb(locale));
      for (final k in keys) {
        expect(strings[k], isNotNull, reason: '$locale $k');
        expect(strings[k], isNot(english[k]), reason: '$locale $k is still English');
        final placeholders = RegExp(r'\{\w+\}').allMatches(strings[k]!).map((m) => m[0]).toList();
        expect(placeholders, k == 'adFreeBuy' ? ['{price}'] : isEmpty, reason: '$locale $k');
      }
    }
  });

  test('English strings about file details cite C11 (FEAT-018 AC-6.2)', () {
    expect(metadataWordsHit(english), contains('privacyFileDetails'));
    expect(metadataClaimProblems(en), isEmpty);
  });

  test('only the allowed keys talk about the network (FR-15)', () {
    expect(connectivityTalk(english), isEmpty);
  });

  test('explainer bodies: at most 160 words, no sentence over 20 words (FR-3 v1.2, FEAT-018 FR-11)', () {
    final bodies = [
      for (final MapEntry(:key, :value) in english.entries)
        if (isPartBody(key)) key == 'privacyCopies' ? '$value ${english['privacyFileDetails']}' : value,
    ];
    expect(bodies, hasLength(6));
    expect(english['privacyFileDetails'], isNotNull);
    expect(bodies.map(words).reduce((a, b) => a + b), lessThanOrEqualTo(160));
    for (final s in bodies.expand(sentences)) {
      expect(words(s), lessThanOrEqualTo(20), reason: s);
    }
  });

  test('Remove-ads strings: short sentences, claim IDs, ad removal only (FEAT-026 FR-18, FR-25, FR-30)', () {
    final keys = english.keys.where(isAdFreeKey).toList();
    expect(keys, hasLength(13));
    expect(bannedClaims({for (final k in keys) k: english[k]!}), isEmpty);
    for (final k in keys) {
      for (final s in sentences(english[k]!)) {
        expect(words(s), lessThanOrEqualTo(20), reason: '$k: $s');
      }
      expect(adFreeOverpromise.hasMatch(english[k]!), isFalse, reason: '$k promises more than ad removal');
    }
    for (final MapEntry(key: k, value: id) in adFreeClaims.entries) {
      expect(((en['@$k'] as Map)['description'] as String), contains(id), reason: k);
    }
    expect(english['adFreeBuy'], contains('{price}'));
    expect(keys.where((k) => k != 'adFreeBuy' && english[k]!.contains('{')), isEmpty);
    expect(connectivityTalk({for (final k in keys) k: english[k]!}), isEmpty);
  });

  test('Ads section: at most 50 words, no sentence over 20 words, every ads key present (FEAT-025 FR-32, F6)', () {
    const keys = ['privacyAdsTitle', 'privacyAds', 'adsChoices', 'adsChoicesNotNeeded', 'adsRemoved',
        'adsChoicesUnavailable', 'adsPolicyLink', 'adsSlotLabel'];
    expect(english.keys.where(isAdsKey).toSet(), keys.toSet());
    expect(words(english['privacyAds']!), lessThanOrEqualTo(adsWordCap));
    expect(adsCopyProblems(english), isEmpty);
    // F8: adsChoicesUnavailable is the neutral message; it names no network, so FR-15 holds.
    expect(connectivityWords.hasMatch(english['adsChoicesUnavailable']!), isFalse);
  });

  group('self-tests', () {
    test('FEAT-025: a banned claim in an ads key and a 21-word sentence each fail', () {
      expect(bannedClaims({...english, 'adsRemoved': 'No data collected.'}), hasLength(1));
      final long = List.filled(21, 'word').join(' ');
      expect(adsCopyProblems({...english, 'adsChoicesNotNeeded': '$long.'}), hasLength(1));
      expect(adsCopyProblems({...english, 'privacyAds': List.filled(51, 'w').join(' ')}), isNotEmpty);
    });

    test('a planted banned phrase fails with the PRD message', () {
      final scratch = {...english, 'privacyOnPhone': 'Your photo never leaves your phone.'};
      expect(bannedClaims(scratch), [
        'privacyOnPhone: Privacy copy contains a banned claim: never leaves. Scope it to ExactSize or remove it (FEAT-016 FR-5).',
      ]);
    });

    test('a missing register ID and a placeholder each fail', () {
      final scratch = {
        ...en,
        'privacyOnPhone': 'Text',
        '@privacyOnPhone': {'description': 'no id'},
        'privacyReads': 'Opens {name}.',
      };
      expect(keyRuleProblems(scratch), hasLength(2));
    });

    test('FEAT-018: a metadata string without C11 fails with the PRD message', () {
      final scratch = {...en, 'exportDone': 'Saved without metadata.', '@exportDone': {'description': 'no id'}};
      expect(metadataClaimProblems(scratch), ['String exportDone makes a metadata claim without a register ID.']);
    });

    test('FEAT-018: "no metadata" and "untraceable" are banned claims', () {
      for (final phrase in ['no metadata', 'untraceable']) {
        final scratch = {...english, 'privacyFileDetails': 'The saved file has $phrase.'};
        expect(bannedClaims(scratch), [
          'privacyFileDetails: Privacy copy contains a banned claim: $phrase. Scope it to ExactSize or remove it (FEAT-016 FR-5).',
        ]);
      }
    });

    test('FEAT-026: an overpromise or a long sentence in a Remove-ads key fails', () {
      expect(adFreeOverpromise.hasMatch('Unlock premium features.'), isTrue);
      expect(adFreeOverpromise.hasMatch('Pay once. ExactSize shows no more ads.'), isFalse);
      expect(bannedClaims({...english, 'adFreePayNote': 'Your payment is encrypted.'}), hasLength(1));
    });

    test('network talk in a key outside the allow-list fails', () {
      expect(connectivityTalk({...english, 'privacyKept': 'Works with no internet needed.'}), hasLength(1));
    });
  });
}
