// FEAT-015-T11 (FR-16, PRD OQ-3, NFR-9): tuning of `qWarn`, the quality below
// which a JPEG success carries the "quality lowered" notice. Reuses the
// FEAT-004-T26 synthetic set and metrics (SSIM, stroke breakup). Host only:
//   flutter test tool/qwarn_study.dart
// Prints quality and share only; no image is written. Not run in CI.
import 'package:exact_size/features/compression/domain/size_search.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'quality_floor_study.dart' hide main;

/// A visible-artefact marker: luma SSIM under [ssimMark], or a signature
/// whose strokes split into more parts than the original.
const ssimMark = 0.95;

void main() {
  test('qWarn study', () {
    final qs = [for (var q = qFloor; q <= 100; q += 5) q];
    final marked = {for (final q in qs) q: <String, int>{'photo': 0, 'signature': 0}};
    final totals = {'photo': 0, 'signature': 0};
    for (final s in samples) {
      final cls = s.signature ? 'signature' : 'photo';
      totals[cls] = totals[cls]! + 1;
      final rgb = s.rgb();
      final n = s.w * s.h;
      final y0 = luma(rgb, n);
      final parts0 = s.signature ? inkStats(y0, s.w, s.h).$2 : 0;
      for (final q in qs) {
        final yq = luma(rgbOf(img.decodeJpg(encode(s, rgb, q))!), n);
        final broken = s.signature && inkStats(yq, s.w, s.h).$2 > parts0;
        if (ssim(y0, yq, s.w, s.h) < ssimMark || broken) marked[q]![cls] = marked[q]![cls]! + 1;
      }
    }
    String share(int q, String c) => '${(marked[q]![c]! * 100 / totals[c]!).round()}%';
    // ignore: avoid_print
    print([
      'T11 share of synthetic cases with an artefact marker (qFloor $qFloor, qWarn $qWarn):',
      'quality  photo  signature',
      for (final q in qs) 'q$q'.padRight(9) + share(q, 'photo').padRight(7) + share(q, 'signature'),
    ].join('\n'));
    expect(qFloor < qWarn && qWarn <= 100, isTrue);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
