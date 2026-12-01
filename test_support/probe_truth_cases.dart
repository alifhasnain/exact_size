import 'dart:io';
import 'dart:typed_data';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/memory_preflight.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/outcome_log.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/size_search.dart';
import 'package:flutter_test/flutter_test.dart';

import 'synthetic_images.dart';

/// Exported JPEGs whose quality is below [floor] (FR-17).
List<int> belowFloor(Iterable<int> qualities, int floor) => [for (final q in qualities) if (q < floor) q];

typedef _Case = ({String row, int w, int h, int channels, Uint8List Function(int w, int h, int ch) make, int? minKb, int maxKb});

/// FEAT-015-T10: probe truth (NFR-3, AC-2.7), quality floor (FR-17, AC-6.4)
/// and the `jpegWouldFit` gate miss count (OQ-T3). Synthetic images only.
///
/// The switched run uses a second buffer built from the same seed: on the
/// device the switched run re-renders the crop, and T02 showed that render
/// is byte-identical, so equal bytes here stand in for it.
/// Shared by the host test and the device matrix (`truth:` rows).
void defineProbeTruthTests({String prefix = ''}) {
  test('the floor check catches a planted quality of qFloor - 1', () {
    expect(belowFloor([qFloor, 75, 100], qFloor), isEmpty);
    expect(belowFloor([qFloor - 1], qFloor), [qFloor - 1]);
  });

  test('probe fits ⇒ switched JPEG run succeeds; no exported JPEG below the floor', () async {
    final cache = Directory.systemTemp.createTempSync('exactsize_f015_t10_');
    addTearDown(() => cache.deleteSync(recursive: true));
    final service = CompressionService(
        CompressionRunner(preflight: MemoryPreflight(readMeminfo: () async => null)), TempFiles(cache), OutcomeLog((_) {}));

    Uint8List photo(int w, int h, int ch, {int noise = 24, int seed = 1}) =>
        syntheticPhoto(w, h, channels: ch, noise: noise, seed: seed);
    final cases = <_Case>[
      for (final (w, h) in [(300, 300), (413, 531), (640, 480)])
        for (final maxKb in [8, 15, 25, 40])
          (row: 'photo_${w}x${h}_max$maxKb', w: w, h: h, channels: 3, make: (w, h, ch) => photo(w, h, ch), minKb: null, maxKb: maxKb),
      for (final maxKb in [6, 12, 20])
        (row: 'noise_max$maxKb', w: 400, h: 400, channels: 3, make: (w, h, ch) => photo(w, h, ch, noise: 90, seed: 3), minKb: null, maxKb: maxKb),
      for (final maxKb in [10, 20])
        (row: 'alpha_photo_max$maxKb', w: 320, h: 240, channels: 4, make: (w, h, ch) => photo(w, h, ch, seed: 5), minKb: null, maxKb: maxKb),
      for (final (minKb, maxKb) in [(20, 50), (40, 60), (80, 100)])
        (row: 'signature_min$minKb', w: 400, h: 150, channels: 3, make: (w, h, ch) => syntheticSignature(w, h, channels: ch), minKb: minKb, maxKb: maxKb),
      for (final (minKb, maxKb) in [(20, 50), (60, 90)])
        (row: 'alpha_signature_min$minKb', w: 400, h: 150, channels: 4, make: (w, h, ch) => syntheticSignature(w, h, channels: ch, seed: 2), minKb: minKb, maxKb: maxKb),
      for (final (minKb, maxKb) in [(30, 60), (100, 150)])
        (row: 'tiny_photo_min$minKb', w: 32, h: 32, channels: 3, make: (w, h, ch) => photo(w, h, ch), minKb: minKb, maxKb: maxKb),
    ];

    NativePixelBuffer buffer(_Case c) {
      final px = NativePixelBuffer.allocate(width: c.w, height: c.h, channels: c.channels, hasTransparency: c.channels == 4);
      px.bytes.setAll(0, c.make(c.w, c.h, c.channels));
      return px;
    }

    var probed = 0, truthful = 0, gateMisses = 0, gateNo = 0;
    final exported = <int>[];
    final reasons = <Reason>{};
    for (final c in cases) {
      final png = await service.compress(CompressionRequest(pixels: buffer(c), minKb: c.minKb, maxKb: c.maxKb, format: OutputFormat.png));
      if (png is! CompressionFailure) continue;
      reasons.add(png.reason);
      final fits = png.probe == JpegProbe.fits || png.probe == JpegProbe.fitsLowQuality;
      final jpeg = await service.compress(CompressionRequest(
          pixels: buffer(c), minKb: c.minKb, maxKb: c.maxKb, format: OutputFormat.jpeg, formatSwitched: true, probe: false));
      if (jpeg is CompressionSuccess) {
        exported.add(jpeg.quality!);
        await File(jpeg.tempFilePath).delete();
      }
      if (fits) {
        probed++;
        expect(jpeg, isA<CompressionSuccess>(), reason: 'NFR-3 truth: ${c.row}');
        if (jpeg is CompressionSuccess) truthful++;
      }
      if (png.reason == Reason.pngAboveMax && !png.jpegWouldFit) {
        gateNo++;
        if (jpeg is CompressionSuccess) gateMisses++; // the gate hid a fit (OQ-T3)
      }
    }
    expect(reasons, containsAll({Reason.pngAboveMax, Reason.pngBelowMin}));
    expect(probed, greaterThan(5));
    expect(truthful, probed);
    expect(belowFloor(exported, qFloor), isEmpty, reason: 'FR-17');
    // ignore: avoid_print
    print('${prefix}FEAT-015 T10 truth $truthful/$probed, exported ${exported.length}, gate-no $gateNo, gate misses $gateMisses');
  });
}
