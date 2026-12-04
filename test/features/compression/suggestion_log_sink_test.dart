import 'dart:io';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/memory_preflight.dart';
import 'package:exact_size/features/compression/data/outcome_log.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/compression_runner_cases.dart';

/// Every line a FEAT-004/FEAT-015 run may log: enum names and codes only.
final _enumOnly = RegExp(r'^exactsize\.(compression outcome=[A-Z_]+( format=(jpeg|png))?( notices=[a-zA-Z,]+)?'
    r'|suggestion code=[A-Z_]+)$');

/// FR-20: no digit, no path or file name, and never the quality signal.
List<String> leaks(Iterable<String> lines) => [
      for (final l in lines)
        if (!_enumOnly.hasMatch(l) || RegExp(r'[0-9/\\]').hasMatch(l) || l.contains('qualityLowered')) l,
    ];

/// FEAT-015-T08: log sinks across every FEAT-015 path (FR-20, NFR-7, AC-9.1).
void main() {
  test('the leak check catches a planted quality number, KB value or path', () {
    expect(leaks(['exactsize.compression outcome=SUCCESS format=jpeg']), isEmpty);
    expect(leaks(['exactsize.suggestion code=PROBE_SKIPPED']), isEmpty);
    expect(leaks(['exactsize.compression outcome=SUCCESS format=jpeg quality=47']), isNotEmpty);
    expect(leaks(['exactsize.compression outcome=TOO_DEGRADED closest=61.3KB']), isNotEmpty);
    expect(leaks(['exactsize.compression outcome=SUCCESS path=/data/user/0/x.jpg']), isNotEmpty);
    expect(leaks(['exactsize.compression outcome=SUCCESS format=jpeg notices=qualityLowered']), isNotEmpty);
  });

  test('every FEAT-015 path logs enum-only lines through every sink', () async {
    final cache = Directory.systemTemp.createTempSync('exactsize_f015_t08_');
    addTearDown(() => cache.deleteSync(recursive: true));
    final wrapper = <String>[], printed = <String>[], errors = <String>[];
    final oldPrint = debugPrint, oldOnError = FlutterError.onError;
    debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
    FlutterError.onError = (d) => errors.add(d.toString());
    addTearDown(() {
      debugPrint = oldPrint;
      FlutterError.onError = oldOnError;
    });

    final preflight = MemoryPreflight(readMeminfo: () async => null);
    final log = OutcomeLog(wrapper.add);
    final service = CompressionService(CompressionRunner(preflight: preflight), TempFiles(cache), log);
    final skipping =
        CompressionService(CompressionRunner(preflight: preflight, probeTimeBox: Duration.zero), TempFiles(cache), log);
    // The default sink goes through debugPrint: capture that path as well.
    final viaDebugPrint = CompressionService(CompressionRunner(preflight: preflight), TempFiles(cache));

    final seen = <Reason>{};
    Future<CompressionResult> go(CompressionService s, CompressionRequest r) async {
      final out = await s.compress(r);
      if (out is CompressionFailure) seen.add(out.reason);
      return out;
    }

    // JPEG: scan windows for ABOVE_MAX, TOO_DEGRADED and a soft-band success.
    for (var maxKb = 1; maxKb <= 40; maxKb++) {
      await go(service, CompressionRequest(pixels: syntheticBuffer(640, 480), maxKb: maxKb, format: OutputFormat.jpeg));
    }
    // PNG above max with a JPEG fit and without, PNG below min.
    await go(service, CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png));
    await go(service, CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 1, format: OutputFormat.png));
    await go(service, CompressionRequest(pixels: syntheticBuffer(24, 24), minKb: 40, maxKb: 60, format: OutputFormat.png));
    // Probe skipped by the time box.
    final skipped = await go(
        skipping, CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png));
    // Switched success.
    await go(service,
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 80, format: OutputFormat.jpeg, formatSwitched: true));
    await go(viaDebugPrint, CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 30, format: OutputFormat.png));
    // NO_FIT is hard to reach with real pixels; its line goes through the same method.
    log.failure(Reason.noFit, const {Notice.narrowRange});
    for (final c in SuggestionCode.values) {
      log.suggestion(c);
    }

    expect(seen, containsAll({Reason.aboveMax, Reason.tooDegraded, Reason.pngAboveMax, Reason.pngBelowMin}));
    expect((skipped as CompressionFailure).probe, JpegProbe.skipped);
    expect(wrapper, contains('exactsize.suggestion code=PROBE_SKIPPED'));
    expect(wrapper.any((l) => l.contains('notices=formatChanged')), isTrue);
    expect(printed, isNotEmpty);
    for (final lines in [wrapper, printed, errors]) {
      expect(leaks(lines), isEmpty);
    }
    expect(errors, isEmpty);
  });

  test('no ad, analytics or crash SDK call site receives compression or suggestion data', () {
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll(r'\', '/');
      final src = f.readAsStringSync();
      // FEAT-025: ad SDK calls live only in lib/features/ads/ (FR-24), which may not import
      // compression or suggestion code (FR-22), so no such call site can receive that data.
      if (path.startsWith('lib/features/ads/')) {
        if (RegExp(r'''import\s+['"][^'"]*(features/compression|compression/)''').hasMatch(src)) hits.add(path);
        continue;
      }
      if (RegExp(r'Crashlytics|FirebaseAnalytics|logEvent\(|MobileAds|AdRequest|dart:developer').hasMatch(src)) {
        hits.add(path);
      }
    }
    expect(hits, isEmpty);
  });
}
