import 'dart:ffi';
import 'dart:math';
import 'dart:typed_data';

import 'package:es_codec/es_codec.dart';
import 'package:exact_size/features/compression/data/turbo_jpeg_encoder.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/compression/domain/size_search.dart' show qFloor;
import 'package:exact_size/features/compression/domain/subsampling.dart';
import 'package:exact_size/features/crop/data/render_plan.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../../../../test_support/fit_nfr3.dart';

/// FEAT-008-T06 (NFR-3, OQ-T3; tech section 8 "NFR-3 plan"): Fit borders are
/// exact 255 in the buffer and after PNG, and JPEG ringing stays within a
/// measured distance D of the content. Worst-case synthetic content only
/// (saturated colour noise, a hard red/black edge) in off-grid content rects.
/// Prints D as a number only.
void main() {
  Uint8List noise(int w, int h) {
    final r = Random(3);
    return Uint8List.fromList([for (var i = 0; i < w * h; i++) ...[r.nextBool() ? 255 : 0, r.nextBool() ? 255 : 0, r.nextBool() ? 255 : 0, 255]]);
  }

  Uint8List redBlack(int w, int h) => Uint8List.fromList([
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) ...(x.isEven ^ y.isEven ? [255, 0, 0, 255] : [0, 0, 0, 255]),
      ]);

  /// The renderer's Fit compose into W×H, then the alpha scan: tight RGB.
  (Uint8List, FitLayout) fitRgb(Uint8List src, int sw, int sh, Target t) {
    final info = SourceInfo(
        rawWidth: sw, rawHeight: sh, mime: 'image/png', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);
    final plan = RenderPlan.of(info, CropRect(0, 0, sw, sh), 0, t, FitMode.fit)!;
    final s = malloc<Uint8>(src.length), out = malloc<Uint8>(t.width * t.height * 4);
    try {
      s.asTypedList(src.length).setAll(0, src);
      plan.composeInto(s, sw, sh, sw * 4, out, alpha: false);
      expect(finishAlpha(out, t.width, t.height), isFalse);
      return (Uint8List.fromList(out.asTypedList(t.width * t.height * 3)), plan.fit!);
    } finally {
      malloc.free(s);
      malloc.free(out);
    }
  }

  /// Chebyshev distance from (x, y) to the content rect.
  int dist(int x, int y, FitLayout l) =>
      max(max(l.x - x, x - (l.x + l.w - 1)), max(l.y - y, y - (l.y + l.h - 1)));

  // (source w, h, target): borders on each axis; content edges off the 8/16-px grid.
  final cases = [
    (400, 150, const Target(301, 301)), // top/bottom, y = 94
    (150, 400, const Target(301, 301)), // sides, x = 94
    (97, 13, const Target(203, 107)), // top/bottom, y = 39
    (13, 97, const Target(107, 203)), // sides, x = 39
  ];
  final sources = {'noise': noise, 'red_black': redBlack};

  test('1. every border byte is 255 in the buffer; 2. a PNG round trip is exact', () {
    for (final (sw, sh, t) in cases) {
      for (final MapEntry(key: name, value: make) in sources.entries) {
        final (rgb, l) = fitRgb(make(sw, sh), sw, sh, t);
        expect(l.hasBorders, isTrue);
        var bad = 0;
        for (var y = 0; y < t.height; y++) {
          for (var x = 0; x < t.width; x++) {
            if (dist(x, y, l) > 0 && (rgb[(y * t.width + x) * 3] != 255 || rgb[(y * t.width + x) * 3 + 1] != 255 || rgb[(y * t.width + x) * 3 + 2] != 255)) bad++;
          }
        }
        expect(bad, 0, reason: '$name ${sw}x$sh → $t');
        final png = img.encodePng(img.Image.fromBytes(width: t.width, height: t.height, bytes: rgb.buffer, numChannels: 3));
        final back = img.decodePng(png)!.getBytes(order: img.ChannelOrder.rgb);
        expect(back, rgb, reason: 'PNG $name ${sw}x$sh → $t');
      }
    }
  });

  test('3. JPEG: border pixels at distance >= $nfr3Distance stay >= 250 (q $qFloor and 100, 4:2:0 and 4:4:4)', () {
    const encoder = TurboJpegEncoder();
    final needed = {for (final s in Subsampling.values) s: 1}; // smallest D that holds, per subsampling
    for (final (sw, sh, t) in cases) {
      for (final make in sources.values) {
        final (rgb, l) = fitRgb(make(sw, sh), sw, sh, t);
        final p = malloc<Uint8>(rgb.length);
        try {
          p.asTypedList(rgb.length).setAll(0, rgb);
          for (final q in [qFloor, 100]) {
            for (final sub in Subsampling.values) {
              final jpeg = encoder.encodeJpeg(p, width: t.width, height: t.height, quality: q, subsampling: sub, optimiseHuffman: true);
              final d = img.decodeJpg(jpeg)!.getBytes(order: img.ChannelOrder.rgb);
              for (var y = 0; y < t.height; y++) {
                for (var x = 0; x < t.width; x++) {
                  final k = dist(x, y, l);
                  if (k <= 0) continue;
                  final o = (y * t.width + x) * 3;
                  if (d[o] < 250 || d[o + 1] < 250 || d[o + 2] < 250) needed[sub] = max(needed[sub]!, k + 1);
                }
              }
            }
          }
        } finally {
          malloc.free(p);
        }
      }
    }
    // ignore: avoid_print
    print('NFR-3 D ${needed.values.reduce(max)} (4:2:0 ${needed[Subsampling.yuv420]}, 4:4:4 ${needed[Subsampling.yuv444]})');
    for (final d in needed.values) {
      expect(d, lessThanOrEqualTo(nfr3Distance));
    }
  });
}
