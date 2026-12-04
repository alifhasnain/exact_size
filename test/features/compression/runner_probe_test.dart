import 'dart:io';
import 'dart:typed_data';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/encoder.dart';
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/compression/domain/subsampling.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/compression_runner_cases.dart';

/// Counts JPEG encodes in the worker isolate (each worker starts at zero).
/// The first is FEAT-004's quick gate pass; the rest are the phase-2 probe.
class _Counting implements Encoder {
  _Counting(this.inner, {this.maxJpeg = 1 << 30, this.delay = Duration.zero, this.oomAfter});
  final Encoder inner;
  final int maxJpeg;
  final Duration delay;
  final int? oomAfter;
  var jpeg = 0;

  @override
  Uint8List encodeJpeg({required int quality, required Subsampling subsampling, required bool optimiseHuffman}) {
    jpeg++;
    if (jpeg > maxJpeg) throw StateError('too many JPEG encodes: $jpeg');
    if (oomAfter != null && jpeg > oomAfter!) throw OutOfMemoryError();
    if (delay > Duration.zero) sleep(delay);
    return inner.encodeJpeg(quality: quality, subsampling: subsampling, optimiseHuffman: optimiseHuffman);
  }

  @override
  Uint8List encodePng() => inner.encodePng();
}

/// Gate pass plus at most 10 probe passes (FEAT-004 NFR-1).
Encoder _capped(Encoder e) => _Counting(e, maxJpeg: 11);

/// No probe encode allowed after the gate pass.
Encoder _gateOnly(Encoder e) => _Counting(e, maxJpeg: 1);
Encoder _slow(Encoder e) => _Counting(e, delay: const Duration(milliseconds: 300));
Encoder _oom(Encoder e) => _Counting(e, oomAfter: 1);

/// FEAT-015-T06: PNG phase 2 (FR-5, FR-19, FR-20, NFR-1, NFR-2).
void main() {
  tearDown(() => expect(NativePixelBuffer.live, 0, reason: 'buffer freed exactly once (AC-9.3)'));

  Future<(PlanResult, List<String>)> run(
    CompressionRequest r, {
    CompressionRunner runner = const CompressionRunner(wrapEncoder: _capped),
    CancelSignal? cancel,
    void Function()? onEarly,
  }) async {
    final events = <String>[];
    final out = await runner.run(
      r,
      cancel: cancel,
      onProgress: (_, _) => events.add('progress'),
      onFailureEarly: (f) {
        expect(f.probe, JpegProbe.notRun, reason: 'early failure comes before the probe');
        events.add('early:${f.reason.code}');
        onEarly?.call();
      },
    );
    events.add('done');
    return (out, events);
  }

  CompressionFailure failure(PlanResult r) => (r as PlanFailed).failure;

  test('PNG_ABOVE_MAX, JPEG fits: early failure first, then the probe; no progress after the early failure', () async {
    final (r, events) = await run(CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png));
    final f = failure(r);
    expect(f.reason, Reason.pngAboveMax);
    expect(f.probe, anyOf(JpegProbe.fits, JpegProbe.fitsLowQuality));
    expect(f.probeFlattened, isFalse);
    final early = events.indexOf('early:PNG_ABOVE_MAX');
    expect(early, greaterThanOrEqualTo(0));
    expect(events.sublist(early + 1), ['done'], reason: 'phase 2 sends no progress');
  });

  test('PNG_ABOVE_MAX with jpegWouldFit false: noFit and zero phase-2 passes', () async {
    final (r, events) = await run(
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 1, format: OutputFormat.png),
        runner: const CompressionRunner(wrapEncoder: _gateOnly));
    final f = failure(r);
    expect((f.reason, f.jpegWouldFit, f.probe), (Reason.pngAboveMax, false, JpegProbe.noFit));
    expect(events, contains('early:PNG_ABOVE_MAX'));
  });

  test('PNG_BELOW_MIN gets a probe too, and a transparent source reports probeFlattened', () async {
    final (r, _) = await run(CompressionRequest(pixels: syntheticBuffer(24, 24), minKb: 40, maxKb: 60, format: OutputFormat.png));
    expect((failure(r).reason, failure(r).probe), (Reason.pngBelowMin, JpegProbe.fits));

    final (r2, _) = await run(
        CompressionRequest(pixels: syntheticBuffer(320, 240, channels: 4), maxKb: 30, format: OutputFormat.png));
    expect(failure(r2).reason, Reason.pngAboveMax);
    expect(failure(r2).probeFlattened, isTrue);
  });

  test('probe: false (switched or already tried) runs no phase 2 and sends no early failure', () async {
    final (r, events) = await run(
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png, probe: false),
        runner: const CompressionRunner(wrapEncoder: _gateOnly));
    expect((failure(r).reason, failure(r).probe), (Reason.pngAboveMax, JpegProbe.notRun));
    expect(events.where((e) => e.startsWith('early')), isEmpty);
  });

  test('time box: a slow probe is skipped within the box plus 1 s, phase-1 failure intact', () async {
    const box = Duration(milliseconds: 700);
    late Stopwatch sinceEarly;
    final (r, _) = await run(
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png),
        runner: const CompressionRunner(wrapEncoder: _slow, probeTimeBox: box),
        onEarly: () => sinceEarly = Stopwatch()..start());
    expect(sinceEarly.elapsed, lessThan(box + const Duration(seconds: 1)));
    final f = failure(r);
    expect((f.reason, f.direction, f.probe), (Reason.pngAboveMax, Direction.tooBig, JpegProbe.skipped));
    expect(f.closestBytes, isNotNull);
  });

  test('cancel during phase 2 gives skipped, never a CANCELLED run failure', () async {
    final cancel = CancelSignal();
    addTearDown(cancel.dispose);
    final (r, _) = await run(
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png),
        runner: const CompressionRunner(wrapEncoder: _slow),
        cancel: cancel,
        onEarly: cancel.cancel);
    expect((failure(r).reason, failure(r).probe), (Reason.pngAboveMax, JpegProbe.skipped));
  });

  test('allocation failure in the probe gives skipped, no crash', () async {
    final (r, _) = await run(CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png),
        runner: const CompressionRunner(wrapEncoder: _oom));
    expect((failure(r).reason, failure(r).probe), (Reason.pngAboveMax, JpegProbe.skipped));
  });

  test('a PNG success and a JPEG run never send an early failure', () async {
    final (ok, e1) = await run(CompressionRequest(pixels: syntheticBuffer(64, 48), maxKb: 500, format: OutputFormat.png));
    expect(ok, isA<ReadyToWrite>());
    final (_, e2) = await run(CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 1, format: OutputFormat.jpeg));
    expect([...e1, ...e2].where((e) => e.startsWith('early')), isEmpty);
  });

  test('no file is left in the system temp folder by a probe run', () async {
    // Loose files only: other test files running in parallel create and delete temp folders here.
    Set<String> files() => Directory.systemTemp.listSync().whereType<File>().map((f) => f.path).toSet();
    final before = files();
    await run(CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png));
    expect(files().difference(before), isEmpty);
  });
}
