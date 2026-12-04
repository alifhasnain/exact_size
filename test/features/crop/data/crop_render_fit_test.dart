import 'dart:ffi';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:es_codec/es_codec.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/data/render_plan.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:exact_size/features/crop/domain/orientation.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-008-T05 (FR-8 to FR-15, NFR-8): the renderer's Fit branch on the host.
/// The host has no BitmapFactory, so a synthetic raw image stands in for the
/// region decode at sample 1; everything after it is the renderer's own code
/// (`RenderPlan.of`, `composeInto`) plus the same `orient` and `finishAlpha`
/// calls as `CropRenderer._render` steps 7–8. Synthetic images only.

const red = [230, 30, 40], green = [40, 200, 60], blue = [30, 60, 220], yellow = [235, 210, 40];
const marker = [200, 0, 200]; // 4-px magenta frame on the upright image's edges

/// Upright pattern: quadrants red, green / blue, yellow, framed by [marker].
/// [alpha]: the left half is half transparent.
Uint8List upright(int w, int h, {bool alpha = false}) {
  final b = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final edge = x < 4 || y < 4 || x >= w - 4 || y >= h - 4;
      final c = edge ? marker : (y < h ~/ 2 ? (x < w ~/ 2 ? red : green) : (x < w ~/ 2 ? blue : yellow));
      final o = (y * w + x) * 4;
      b
        ..[o] = c[0]
        ..[o + 1] = c[1]
        ..[o + 2] = c[2]
        ..[o + 3] = alpha && x < w ~/ 2 ? 128 : 255;
    }
  }
  return b;
}

final class Out {
  Out(this.w, this.h, this.channels, this.bytes, this.plan, this.resamples);
  final int w, h, channels;
  final Uint8List bytes;
  final RenderPlan plan;
  final int resamples;
  List<int> px(int x, int y) => bytes.sublist((y * w + x) * channels, (y * w + x + 1) * channels);
  String get sha => sha256.convert(bytes).toString();
}

/// Stores [up] (upright sw×sh) as raw pixels for EXIF [exif], then renders it
/// like the worker: plan, region, one resample, orient, alpha scan.
Out render(Uint8List up, int sw, int sh, Target t, {int exif = 1, int turns = 0, FitMode mode = FitMode.fit, bool alpha = false}) {
  final toUpright = Orientation.fromExif(exif);
  final (rawW, rawH) = toUpright.quarterTurns.isOdd ? (sh, sw) : (sw, sh);
  final raw = malloc<Uint8>(sw * sh * 4), up0 = malloc<Uint8>(sw * sh * 4);
  var first = malloc<Uint8>(1);
  try {
    up0.asTypedList(sw * sh * 4).setAll(0, up);
    final inv = toUpright.inverse;
    orient(up0, sw, sh, 4, raw, mirrored: inv.mirrored, quarterTurns: inv.quarterTurns);
    final info = SourceInfo(
        rawWidth: rawW, rawHeight: rawH, mime: 'image/png', exifOrientation: exif, isAnimated: false, hasAlpha: alpha, decodePath: DecodePath.region);
    final (ow, oh) = Orientation.fromExif(exif).then(Orientation.rotation(turns)).orientedSize(rawW, rawH);
    final rect = mode == FitMode.fit ? CropRect(0, 0, ow, oh) : CropMath.toCropRect(CropMath.initial(info, t, quarterTurns: turns), info, t);
    final plan = RenderPlan.of(info, rect, turns, t, mode)!;
    malloc.free(first);
    first = malloc<Uint8>(plan.rw * plan.rh * 4);
    final before = RenderPlan.debugResampleCalls;
    final r = plan.raw;
    plan.composeInto(raw + (r.y * rawW + r.x) * 4, r.w, r.h, rawW * 4, first, alpha: alpha);
    final resamples = RenderPlan.debugResampleCalls - before;
    var (w, h) = (plan.rw, plan.rh);
    if (!plan.d4.isIdentity) {
      final second = malloc<Uint8>(w * h * 4);
      orient(first, w, h, 4, second, mirrored: plan.d4.mirrored, quarterTurns: plan.d4.quarterTurns);
      malloc.free(first);
      first = second;
      (w, h) = plan.d4.orientedSize(w, h);
    }
    final ch = finishAlpha(first, w, h) ? 4 : 3;
    return Out(w, h, ch, Uint8List.fromList(first.asTypedList(w * h * ch)), plan, resamples);
  } finally {
    malloc.free(raw);
    malloc.free(up0);
    malloc.free(first);
  }
}

bool near(List<int> p, List<int> c, [int tol = 40]) => [0, 1, 2].every((i) => (p[i] - c[i]).abs() <= tol);
bool white(List<int> p) => p.every((v) => v == 255);

/// Every pixel outside [l] is pure white (RGB and, with 4 channels, alpha).
int nonWhiteBorderPixels(Out o, FitLayout l) {
  var n = 0;
  for (var y = 0; y < o.h; y++) {
    for (var x = 0; x < o.w; x++) {
      if (x >= l.x && x < l.x + l.w && y >= l.y && y < l.y + l.h) continue;
      if (!white(o.px(x, y))) n++;
    }
  }
  return n;
}

/// Quadrant colours sampled inside the content rect, upright order.
List<String> quadrants(Out o, FitLayout l) => [
      for (final (fx, fy) in [(.25, .25), (.75, .25), (.25, .75), (.75, .75)])
        () {
          final p = o.px(l.x + (l.w * fx).floor(), l.y + (l.h * fy).floor());
          for (final (name, c) in [('red', red), ('green', green), ('blue', blue), ('yellow', yellow)]) {
            if (near(p, c)) return name;
          }
          return 'other';
        }(),
    ];

void main() {
  test('AC-1.1: 4000×3000 into 300×300 is 300×225 at y 37, borders white, one resample on fw×fh', () {
    final o = render(upright(4000, 3000), 4000, 3000, const Target(300, 300));
    final l = o.plan.fit!;
    expect((o.w, o.h, o.channels), (300, 300, 3));
    expect((l.x, l.y, l.w, l.h), (0, 37, 300, 225));
    expect(nonWhiteBorderPixels(o, l), 0);
    expect(o.resamples, 1);
    expect(o.plan.sample, CropMath.sampleSize(const CropRect(0, 0, 4000, 3000), const Target(300, 225)));
    expect(quadrants(o, l), ['red', 'green', 'blue', 'yellow']);
  });

  test('AC-1.2: 3000×4000 into 400×300 is 225×300 with 87 px left and 88 px right', () {
    final o = render(upright(3000, 4000), 3000, 4000, const Target(400, 300));
    final l = o.plan.fit!;
    expect((l.x, l.y, l.w, l.h), (87, 0, 225, 300));
    expect(400 - l.x - l.w, 88);
    expect(nonWhiteBorderPixels(o, l), 0);
    expect(o.resamples, 1);
  });

  test('FR-8: aspect within 0.5 px and the marked edges reach the content rect edges', () {
    for (final (sw, sh, t) in [(400, 300, const Target(300, 300)), (300, 400, const Target(401, 301)), (97, 13, const Target(151, 101))]) {
      final o = render(upright(sw, sh), sw, sh, t);
      final l = o.plan.fit!;
      if (l.w == t.width) expect((l.h - sh * t.width / sw).abs(), lessThanOrEqualTo(0.5));
      if (l.h == t.height) expect((l.w - sw * t.height / sh).abs(), lessThanOrEqualTo(0.5));
      for (final (x, y) in [(l.x, l.y + l.h ~/ 2), (l.x + l.w - 1, l.y + l.h ~/ 2), (l.x + l.w ~/ 2, l.y), (l.x + l.w ~/ 2, l.y + l.h - 1)]) {
        expect(near(o.px(x, y), marker, 70), isTrue, reason: '${sw}x$sh → $t edge ($x, $y)');
      }
    }
  });

  test('FR-14: 8 EXIF orientations × landscape and portrait targets, odd leftovers: borders on the right axis, image upright', () {
    const cases = [(Target(151, 151), BorderAxis.topBottom), (Target(101, 200), BorderAxis.topBottom), (Target(301, 100), BorderAxis.sides)];
    for (var exif = 1; exif <= 8; exif++) {
      for (final (t, axis) in cases) {
        final o = render(upright(120, 80), 120, 80, t, exif: exif);
        final l = o.plan.fit!;
        final why = 'exif $exif → $t';
        expect((o.w, o.h), (t.width, t.height), reason: why);
        expect(l.axis, axis, reason: why);
        expect(nonWhiteBorderPixels(o, l), 0, reason: why);
        expect(quadrants(o, l), ['red', 'green', 'blue', 'yellow'], reason: why);
      }
    }
  });

  test('manual turn in Fit: borders follow the turned shape', () {
    final o = render(upright(120, 80), 120, 80, const Target(151, 151), turns: 1);
    final l = o.plan.fit!;
    expect(l.axis, BorderAxis.sides); // 80×120 after the turn
    expect(nonWhiteBorderPixels(o, l), 0);
    expect(quadrants(o, l), ['blue', 'red', 'yellow', 'green']); // turned clockwise
  });

  test('FR-11, FR-15: transparent source keeps alpha in the content and opaque white borders; opaque source gives 3 channels', () {
    final a = render(upright(120, 80, alpha: true), 120, 80, const Target(151, 151), alpha: true);
    final l = a.plan.fit!;
    expect(a.channels, 4);
    expect(nonWhiteBorderPixels(a, l), 0); // includes border alpha 255
    expect(a.px(l.x + 10, l.y + l.h ~/ 2)[3], lessThan(255));
    final b = render(upright(120, 80), 120, 80, const Target(151, 151));
    expect(b.channels, 3);
  });

  test('FR-12: two renders are byte-identical', () {
    final a = render(upright(97, 61), 97, 61, const Target(150, 150), exif: 6);
    final b = render(upright(97, 61), 97, 61, const Target(150, 150), exif: 6);
    expect(a.sha, b.sha);
  });

  test('FR-13, AC-7.1: equal ratio Fit equals Fill at its initial crop', () {
    for (final exif in [1, 6]) {
      final fit = render(upright(800, 600), 800, 600, const Target(400, 300), exif: exif);
      final fill = render(upright(800, 600), 800, 600, const Target(400, 300), exif: exif, mode: FitMode.fill);
      expect(fit.plan.fit!.hasBorders, isFalse);
      expect(fit.sha, fill.sha, reason: 'exif $exif');
    }
  });

  test('AC-7.2: 1001×1000 into 300×300 has no border pixel', () {
    final o = render(upright(1001, 1000), 1001, 1000, const Target(300, 300));
    final l = o.plan.fit!;
    expect((l.x, l.y, l.w, l.h), (0, 0, 300, 300));
    var whiteRows = 0;
    for (final y in [0, 299]) {
      if (List.generate(300, (x) => o.px(x, y)).every(white)) whiteRows++;
    }
    expect(whiteRows, 0);
  });

  test('AC-6.3 (T17): 4:3 into 1000×10 renders exactly 1000×10 with side borders', () {
    final o = render(upright(400, 300), 400, 300, const Target(1000, 10));
    expect((o.w, o.h, o.bytes.length), (1000, 10, 1000 * 10 * o.channels));
    final l = o.plan.fit!;
    expect((l.w, l.h, l.percent), (13, 10, 1));
    expect(white(o.px(0, 5)) && white(o.px(999, 5)), isTrue);
    expect(o.resamples, 1);
  });

  test('step 1: Fit with a rect that is not the whole image is refused (INTERNAL_ERROR)', () {
    const info = SourceInfo(
        rawWidth: 120, rawHeight: 80, mime: 'image/png', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);
    expect(RenderPlan.of(info, const CropRect(0, 0, 119, 80), 0, const Target(151, 151), FitMode.fit), isNull);
    expect(RenderPlan.of(info, const CropRect(0, 0, 120, 80), 0, const Target(151, 151), FitMode.fit), isNotNull);
  });

  test('Fill keeps the tight call: no prefill, whole buffer, one resample', () {
    final o = render(upright(400, 300), 400, 300, const Target(97, 61), mode: FitMode.fill);
    expect(o.plan.fit, isNull);
    expect(o.plan.content, const CropRect(0, 0, 97, 61));
    expect(o.resamples, 1);
    expect(o.plan.toString(), isNot(matches(RegExp(r'\d'))));
  });
}
