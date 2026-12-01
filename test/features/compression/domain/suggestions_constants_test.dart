import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/size_search.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:flutter_test/flutter_test.dart';

/// NFR-9: the soft band sits strictly above the floor and at most 100.
bool bandValid(int floor, int warn) => floor < warn && warn <= 100;

/// FEAT-015-T04: constants, `qualityLowered()` (FR-16, FR-17), and no image
/// numbers in `toString()` (FR-20).
void main() {
  test('NFR-9: qFloor < qWarn <= 100, and a planted qWarn = qFloor fails', () {
    expect(bandValid(qFloor, qWarn), isTrue);
    expect(bandValid(qFloor, qFloor), isFalse);
    expect(bandValid(qFloor, 101), isFalse);
    expect((maxSwitches, maxItems), (2, 2));
    expect(probeTimeBox, const Duration(seconds: 8));
  });

  test('qualityLowered: JPEG, unpadded, quality in [qFloor, qWarn) only (AC-6.1 to AC-6.3)', () {
    const jpeg = OutputFormat.jpeg, png = OutputFormat.png;
    expect(qualityLowered(jpeg, qFloor, 0), isTrue);
    expect(qualityLowered(jpeg, qWarn - 1, 0), isTrue);
    expect(qualityLowered(jpeg, qWarn, 0), isFalse, reason: 'qWarn itself is outside the band');
    expect(qualityLowered(jpeg, 100, 0), isFalse);
    expect(qualityLowered(jpeg, qFloor, 12), isFalse, reason: 'padded files were raised, not lowered');
    expect(qualityLowered(jpeg, null, 0), isFalse);
    expect(qualityLowered(png, qFloor, 0), isFalse);
    expect(qualityLowered(jpeg, qFloor - 1, 0), isFalse, reason: 'below the floor never succeeds (FR-17)');
  });

  test('new fields default to today behaviour', () {
    const f = CompressionFailure(reason: Reason.pngAboveMax, closestBytes: 123456);
    expect((f.probe, f.probeFlattened), (JpegProbe.notRun, false));
    final px = NativePixelBuffer.allocate(width: 2, height: 2, channels: 3, hasTransparency: false);
    addTearDown(px.free);
    final r = CompressionRequest(pixels: px, maxKb: 98765, minKb: 4321, format: OutputFormat.png);
    expect((r.formatSwitched, r.probe), (false, true));
  });

  test('toString of failure and request holds no quality or size digits (FR-20)', () {
    const f = CompressionFailure(reason: Reason.tooDegraded, closestBytes: 123456, probe: JpegProbe.fitsLowQuality);
    final px = NativePixelBuffer.allocate(width: 2, height: 2, channels: 3, hasTransparency: false);
    addTearDown(px.free);
    final r = CompressionRequest(pixels: px, maxKb: 98765, minKb: 4321, format: OutputFormat.jpeg, formatSwitched: true);
    for (final s in [f.toString(), r.toString()]) {
      expect(RegExp(r'\d').hasMatch(s), isFalse, reason: s);
    }
  });
}
