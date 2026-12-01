import 'dart:typed_data';

import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/turbo_jpeg_encoder.dart';
import 'package:exact_size/features/compression/domain/byte_window.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/encoder.dart';
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/compression/domain/size_search.dart';
import 'package:exact_size/features/compression/domain/subsampling.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../test_support/synthetic_images.dart';

/// Real libjpeg-turbo encoder over one synthetic buffer (ADR-002).
final class _Turbo implements Encoder {
  _Turbo(this.px);
  final NativePixelBuffer px;

  @override
  Uint8List encodeJpeg({required int quality, required Subsampling subsampling, required bool optimiseHuffman}) =>
      const TurboJpegEncoder().encodeJpeg(px.pointer,
          width: px.width, height: px.height, quality: quality, subsampling: subsampling, optimiseHuffman: optimiseHuffman);

  @override
  Uint8List encodePng() => throw UnimplementedError();
}

/// FEAT-015-T03 (gate G-C, PRD OQ-7, FR-3): for `TOO_DEGRADED`,
/// `closestBytes` is the size of the file the app would make at the quality
/// floor (config A at [qFloor], same encoder settings), so the
/// "smallest we'd make is about [X] KB" sentence is true.
void main() {
  for (final (w, h, seed, noise) in [(600, 800, 1, 24), (1200, 900, 7, 40), (413, 531, 3, 60)]) {
    test('detailed synthetic photo $w×$h (noise $noise): closestBytes equals A@qFloor', () {
      final px = NativePixelBuffer.allocate(width: w, height: h, channels: 3, hasTransparency: false);
      addTearDown(px.free);
      px.bytes.setAll(0, syntheticPhoto(w, h, seed: seed, noise: noise));
      final enc = _Turbo(px);
      int size(int q) => enc.encodeJpeg(quality: q, subsampling: Subsampling.yuv420, optimiseHuffman: true).length;
      final atFloor = size(qFloor), atOne = size(1);
      expect(atOne, lessThan(atFloor), reason: 'room for a window that only quality < floor fits');

      // Ceiling between A@1 and A@floor: fits only below the floor.
      final hi = (atOne + atFloor) ~/ 2;
      final r = planJpeg(enc, ByteWindow.bytes(0, hi));
      expect(r, isA<PlanFailed>());
      final f = (r as PlanFailed).failure;
      expect(f.reason, Reason.tooDegraded);
      expect(f.closestBytes, atFloor, reason: 'G-C: closestBytes is the size at the floor');
    });
  }
}
