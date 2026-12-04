import 'dart:math';

import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-008-T02: FR-6, FR-7, FR-12, FR-13, FR-21, FR-34, NFR-8, NFR-9.
void main() {
  // (source w, source h, W, H) → (x, y, w, h, percent or null when no borders, axis).
  final table = <String, (int, int, int, int, int, int, int, int, int?, BorderAxis?)>{
    'AC-1.1 4000×3000 → 300×300': (4000, 3000, 300, 300, 0, 37, 300, 225, 75, BorderAxis.topBottom),
    'AC-1.2 3000×4000 → 400×300': (3000, 4000, 400, 300, 87, 0, 225, 300, 56, BorderAxis.sides),
    'AC-6.1 4000×300 → 300×300': (4000, 300, 300, 300, 0, 138, 300, 23, 8, BorderAxis.topBottom),
    'AC-6.2 2×100 → 300×300': (2, 100, 300, 300, 147, 0, 6, 300, 2, BorderAxis.sides),
    'AC-6.3 4:3 → 1000×10': (4000, 3000, 1000, 10, 493, 0, 13, 10, 1, BorderAxis.sides),
    'AC-7.1 equal ratio 4000×3000 → 400×300': (4000, 3000, 400, 300, 0, 0, 400, 300, null, null),
    'AC-7.2 1001×1000 → 300×300': (1001, 1000, 300, 300, 0, 0, 300, 300, null, null),
    '1×1 → 300×80 (PRD section 9)': (1, 1, 300, 80, 110, 0, 80, 80, 27, BorderAxis.sides),
  };

  for (final MapEntry(key: name, value: r) in table.entries) {
    test(name, () {
      final (sw, sh, tw, th, x, y, w, h, percent, axis) = r;
      final l = FitMath.layout(sw, sh, Target(tw, th));
      expect((l.x, l.y, l.w, l.h), (x, y, w, h));
      expect(l.hasBorders, percent != null);
      expect(l.axis, axis);
      if (percent != null) expect(l.percent, percent);
    });
  }

  test('AC-6.1 and AC-6.2 are small; AC-1.1 and 1×1 → 300×80 (27%) are not', () {
    expect(FitMath.layout(4000, 300, const Target(300, 300)).small, isTrue);
    expect(FitMath.layout(2, 100, const Target(300, 300)).small, isTrue);
    expect(FitMath.layout(4000, 3000, const Target(300, 300)).small, isFalse);
    expect(FitMath.layout(1, 1, const Target(300, 80)).small, isFalse);
    expect(FitMath.layout(4000, 3000, const Target(400, 300)).small, isFalse);
  });

  test('odd leftovers go right and bottom', () {
    final top = FitMath.layout(4000, 3000, const Target(300, 300)); // 75 px left over
    expect(300 - top.y - top.h, top.y + 1);
    final side = FitMath.layout(3000, 4000, const Target(400, 300)); // 175 px left over
    expect(400 - side.x - side.w, side.x + 1);
  });

  test('sweep 1:10000 to 10000:1: in bounds, one axis, centred, percent 1..99, small exact', () {
    const targets = [Target(1, 1), Target(300, 300), Target(300, 80), Target(80, 300), Target(1000, 10), Target(6000, 4000)];
    final sides = [1, 2, 3, 7, 10, 99, 100, 101, 1000, 1001, 4000, 10000];
    var n = 0;
    for (final t in targets) {
      for (final sw in sides) {
        for (final sh in sides) {
          final l = FitMath.layout(sw, sh, t);
          final where = '${sw}x$sh → $t';
          expect(l.w, inInclusiveRange(1, t.width), reason: where);
          expect(l.h, inInclusiveRange(1, t.height), reason: where);
          expect(l.w == t.width || l.h == t.height, isTrue, reason: where);
          final lx = l.x, rx = t.width - l.x - l.w, ty = l.y, by = t.height - l.y - l.h;
          expect(rx - lx, inInclusiveRange(0, 1), reason: where);
          expect(by - ty, inInclusiveRange(0, 1), reason: where);
          expect(l.share, inInclusiveRange(0, 1), reason: where);
          if (l.hasBorders) {
            expect(l.percent, inInclusiveRange(1, 99), reason: where);
            expect(l.small, 4 * l.w * l.h < t.width * t.height, reason: where);
          } else {
            expect(l.small, isFalse, reason: where);
            expect(l.axis, isNull, reason: where);
          }
          n++;
        }
      }
    }
    expect(n, targets.length * sides.length * sides.length);
  });

  test('random sources stay within 1 px of the exact ratio (FR-6 rounding)', () {
    final rnd = Random(8);
    for (var i = 0; i < 2000; i++) {
      final sw = 1 + rnd.nextInt(10000), sh = 1 + rnd.nextInt(10000);
      final t = Target(1 + rnd.nextInt(6000), 1 + rnd.nextInt(6000));
      final l = FitMath.layout(sw, sh, t);
      if (l.w == t.width && l.h > 1 && l.h < t.height) expect((l.h - sh * t.width / sw).abs(), lessThanOrEqualTo(0.5));
      if (l.h == t.height && l.w > 1 && l.w < t.width) expect((l.w - sw * t.height / sh).abs(), lessThanOrEqualTo(0.5));
    }
  });

  test('pure: same input, same layout (FR-12)', () {
    final a = FitMath.layout(4000, 300, const Target(300, 300));
    final b = FitMath.layout(4000, 300, const Target(300, 300));
    expect((a.x, a.y, a.w, a.h, a.percent), (b.x, b.y, b.w, b.h, b.percent));
  });

  test('toString holds no geometry digits (FR-34)', () {
    for (final l in [
      FitMath.layout(4000, 300, const Target(300, 300)),
      FitMath.layout(2, 100, const Target(300, 300)),
      FitMath.layout(4000, 3000, const Target(400, 300)),
    ]) {
      expect(l.toString(), isNot(matches(RegExp(r'\d'))));
    }
  });

  test('FitMode has exactly fill and fit; smallShare is 25%', () {
    expect(FitMode.values, [FitMode.fill, FitMode.fit]);
    expect(FitMath.smallShare, 0.25);
  });
}
