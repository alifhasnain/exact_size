import 'dart:ffi';
import 'dart:math';
import 'dart:typed_data';

import 'package:es_codec/es_codec.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-008-T04 (FR-9, FR-10, tech R1): `resample` with a wider `outStride`
/// writes only its sub-rect of a 255-prefilled buffer, for both alpha layouts
/// and every filter; a stride below `outWidth * 4` is an error, not a write.
/// Synthetic noise only.
void main() {
  Uint8List noise(int w, int h, int seed) {
    final r = Random(seed);
    return Uint8List.fromList([for (var i = 0; i < w * h * 4; i++) r.nextInt(256)]);
  }

  /// Resamples [w]×[h] noise into the [fw]×[fh] rect at ([ox], [oy]) of a
  /// 255-filled [bw]×[bh] RGBA buffer; returns the whole buffer.
  Uint8List compose(int w, int h, int bw, int bh, int ox, int oy, int fw, int fh,
      {required bool alpha, required ResampleFilter filter}) {
    final src = noise(w, h, w * 31 + h);
    final input = malloc<Uint8>(src.length), out = malloc<Uint8>(bw * bh * 4);
    try {
      input.asTypedList(src.length).setAll(0, src);
      out.asTypedList(bw * bh * 4).fillRange(0, bw * bh * 4, 255);
      resample(input, w, h, w * 4, out + (oy * bw + ox) * 4, fw, fh, alpha: alpha, filter: filter, outStride: bw * 4);
      return Uint8List.fromList(out.asTypedList(bw * bh * 4));
    } finally {
      malloc.free(input);
      malloc.free(out);
    }
  }

  // (source w, source h, buffer W, H, content x, y, w, h): off-grid rects, borders on each axis, odd leftovers.
  const rects = [
    (400, 30, 300, 300, 0, 138, 300, 23),
    (2, 100, 300, 300, 147, 0, 6, 300),
    (300, 400, 401, 301, 87, 0, 226, 301),
    (97, 13, 151, 101, 0, 41, 151, 20),
    (1, 1, 300, 80, 110, 0, 80, 80),
  ];

  for (final alpha in [false, true]) {
    for (final filter in ResampleFilter.values) {
      test('every byte outside the sub-rect stays 255 (alpha $alpha, ${filter.name})', () {
        for (final (w, h, bw, bh, ox, oy, fw, fh) in rects) {
          final b = compose(w, h, bw, bh, ox, oy, fw, fh, alpha: alpha, filter: filter);
          var outside = 0, changedInside = 0;
          for (var y = 0; y < bh; y++) {
            for (var x = 0; x < bw; x++) {
              final inside = x >= ox && x < ox + fw && y >= oy && y < oy + fh;
              for (var c = 0; c < 4; c++) {
                final v = b[(y * bw + x) * 4 + c];
                if (!inside && v != 255) outside++;
                if (inside && v != 255) changedInside++;
              }
            }
          }
          expect(outside, 0, reason: '${w}x$h into ${bw}x$bh');
          expect(changedInside, greaterThan(0), reason: 'the sub-rect was written');
        }
      });
    }
  }

  test('a wider stride gives the same content pixels as a tight buffer', () {
    final wide = compose(97, 13, 151, 101, 0, 41, 151, 20, alpha: false, filter: ResampleFilter.catmullRom);
    final src = noise(97, 13, 97 * 31 + 13);
    final input = malloc<Uint8>(src.length), out = malloc<Uint8>(151 * 20 * 4);
    try {
      input.asTypedList(src.length).setAll(0, src);
      resample(input, 97, 13, 97 * 4, out, 151, 20, alpha: false);
      expect(wide.sublist(41 * 151 * 4, 61 * 151 * 4), out.asTypedList(151 * 20 * 4));
    } finally {
      malloc.free(input);
      malloc.free(out);
    }
  });

  test('outStride below outWidth * 4 is an error and writes nothing', () {
    final input = malloc<Uint8>(16 * 16 * 4), out = malloc<Uint8>(64 * 64 * 4);
    try {
      input.asTypedList(16 * 16 * 4).fillRange(0, 16 * 16 * 4, 7);
      out.asTypedList(64 * 64 * 4).fillRange(0, 64 * 64 * 4, 255);
      expect(() => resample(input, 16, 16, 64, out, 32, 32, alpha: false, outStride: 32 * 4 - 1), throwsStateError);
      expect(out.asTypedList(64 * 64 * 4).every((v) => v == 255), isTrue);
    } finally {
      malloc.free(input);
      malloc.free(out);
    }
  });
}
