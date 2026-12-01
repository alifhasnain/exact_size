import 'dart:io';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/outcome_log.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test_support/synthetic_images.dart';

/// FEAT-015-T12 (NFR-1, NFR-2, FR-19, OQ-T2): probe time and peak memory on
/// device, with synthetic sources made at runtime. Prints aggregate numbers
/// only. Run through crop_data_matrix.dart.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late CompressionService service;
  setUpAll(() async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/f015_t12')..createSync(recursive: true);
    service = CompressionService(const CompressionRunner(), TempFiles(dir), OutcomeLog((_) {}));
  });

  NativePixelBuffer photo(int w, int h) {
    final px = NativePixelBuffer.allocate(width: w, height: h, channels: 3, hasTransparency: false);
    px.bytes.setAll(0, syntheticPhoto(w, h, seed: 7));
    return px;
  }

  /// One PNG job that fails above max, timed from the early failure to the end.
  Future<(Duration, JpegProbe)> probeOnce(int w, int h, int maxKb) async {
    Stopwatch? sw;
    final r = await service.compress(
        CompressionRequest(pixels: photo(w, h), maxKb: maxKb, format: OutputFormat.png),
        onFailureEarly: (_) => sw = Stopwatch()..start());
    final f = r as CompressionFailure;
    expect(f.reason, Reason.pngAboveMax);
    return (sw?.elapsed ?? Duration.zero, f.probe);
  }

  testWidgets('probe-time:2mp and probe-mem:2mp', (_) async {
    final rssBefore = ProcessInfo.currentRss;
    final times = <int>[];
    final outcomes = <JpegProbe>{};
    for (var i = 0; i < 7; i++) {
      final (t, probe) = await probeOnce(1600, 1250, 800);
      times.add(t.inMilliseconds);
      outcomes.add(probe);
    }
    times.sort();
    final median = times[times.length ~/ 2], p95 = times.last;
    final peakMb = (ProcessInfo.maxRss - rssBefore) ~/ (1024 * 1024);
    // ignore: avoid_print
    print('FEAT-015 probe-time:2mp median ${median}ms p95 ${p95}ms; probe-mem:2mp peak RSS +${peakMb}MB; '
        'outcomes ${outcomes.map((e) => e.name).join(',')}');
    expect(outcomes.difference({JpegProbe.fits, JpegProbe.fitsLowQuality, JpegProbe.noFit, JpegProbe.skipped}), isEmpty);
  });

  testWidgets('probe-mem:24mp ends in a probe result or skipped, never a crash', (_) async {
    final rssBefore = ProcessInfo.currentRss;
    final r = await service.compress(CompressionRequest(pixels: photo(6000, 4000), maxKb: 2000, format: OutputFormat.png));
    final peakMb = (ProcessInfo.maxRss - rssBefore) ~/ (1024 * 1024);
    final f = r as CompressionFailure;
    // ignore: avoid_print
    print('FEAT-015 probe-mem:24mp reason ${f.reason.code} probe ${f.probe.name}; peak RSS +${peakMb}MB');
    expect(
        f.reason, anyOf(Reason.pngAboveMax, Reason.imageTooLarge, Reason.outOfMemoryHandled));
  });
}
