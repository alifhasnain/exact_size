import 'dart:io';

import 'package:exact_size/features/ads/domain/ad_placement.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-025-T18 (FR-14, FR-15, NFR-7): ads are built in exactly one place, the pick screen, and no
/// photo screen (crop, target, result in every state, export, explainer, error booths) builds or
/// imports an ad slot. A pushed route hides and releases the pick slot (ad_slot_test.dart).
const reviewed = {'lib/features/pick/presentation/pick_screen.dart': AdPlacement.pick};

/// Every screen that shows, decodes or previews user pixels, or is listed in FR-15.
const photoScreenDirs = [
  'lib/features/crop/',
  'lib/features/target/',
  'lib/features/compression/',
  'lib/features/preview/',
  'lib/features/export/',
  'lib/features/presets/',
  'lib/features/privacy/',
  'lib/features/ad_free/', // FEAT-026 FR-19: the Remove-ads screen never shows an ad
];

final _slot = RegExp(r'\bAdSlot\(');
final _placement = RegExp(r'AdPlacement\.(\w+)');

List<String> placementProblems(Map<String, String> files) => [
      for (final MapEntry(key: path, value: src) in files.entries)
        if (!path.startsWith('lib/features/ads/') && _slot.hasMatch(src))
          if (!reviewed.containsKey(path) ||
              _placement.allMatches(src).map((m) => m.group(1)).toSet().difference({reviewed[path]!.name}).isNotEmpty)
            'Ad placement ${_placement.firstMatch(src)?.group(1) ?? '[VALUE]'} or screen $path is not on the reviewed list (FEAT-025 FR-14).',
      for (final MapEntry(key: path, value: src) in files.entries)
        if (photoScreenDirs.any(path.startsWith) && RegExp(r'ad_slot\.dart|AdSlot\b').hasMatch(src))
          'Screen $path shows user pixels and must have no ad (FEAT-025 FR-15).',
    ];

Map<String, String> _tree() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll(r'\', '/'): f.readAsStringSync(),
    };

void main() {
  test('AdSlot appears only on the pick screen, as AdPlacement.pick (FR-14)', () {
    final tree = _tree();
    expect(tree['lib/features/pick/presentation/pick_screen.dart'], contains('AdSlot(placement: AdPlacement.pick'));
    expect(placementProblems(tree), isEmpty);
  });

  test('photo screens build no ad slot (FR-15)', () {
    final tree = _tree();
    for (final dir in photoScreenDirs) {
      expect(tree.keys.where((k) => k.startsWith(dir)), isNotEmpty, reason: '$dir moved: update this list');
    }
  });

  test('self-test: an AdSlot planted in the crop screen fails with the PRD message', () {
    final tree = _tree();
    const crop = 'lib/features/crop/presentation/crop_screen.dart';
    final found = placementProblems({...tree, crop: '${tree[crop]}\nfinal x = AdSlot(placement: AdPlacement.pick, active: true);'});
    expect(found, contains('Ad placement pick or screen $crop is not on the reviewed list (FEAT-025 FR-14).'));
    expect(found, contains('Screen $crop shows user pixels and must have no ad (FEAT-025 FR-15).'));
  });

  test('self-test: an AdSlot planted in the Remove-ads screen fails (FEAT-026 FR-19)', () {
    final tree = _tree();
    const screen = 'lib/features/ad_free/presentation/remove_ads_screen.dart';
    final found = placementProblems({...tree, screen: '${tree[screen]}\nfinal x = AdSlot(placement: AdPlacement.pick, active: true);'});
    expect(found, contains('Screen $screen shows user pixels and must have no ad (FEAT-025 FR-15).'));
  });
}
