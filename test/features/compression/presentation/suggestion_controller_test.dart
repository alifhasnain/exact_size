import 'dart:io';
import 'dart:typed_data';

import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:exact_size/features/compression/presentation/suggestion_controller.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../test_support/test_pixels.dart';

/// FEAT-015-T09: tried list, chain limit, double-tap guard and the format
/// override on a copy (FR-7, FR-15, FR-24, AC-2.4, AC-7.3, AC-7.4).
void main() {
  late ProviderContainer c;
  SuggestionController ctl() => c.read(suggestionControllerProvider.notifier);
  SuggestionState st() => c.read(suggestionControllerProvider);

  setUp(() => c = ProviderContainer());
  tearDown(() => c.dispose());

  test('a 4-tap chain never repeats a (format, mode) pair and stops at 2 switches (AC-7.3)', () {
    // The first run was a PNG in Fit; each tap takes the engine's first switch.
    ctl().markTried(OutputFormat.png, fit: true);
    var run = (format: OutputFormat.png, fit: true);
    final runs = [run];
    for (var tap = 0; tap < 4; tap++) {
      final items = suggest(SuggestionInput(
          reason: run.format == OutputFormat.png ? Reason.pngBelowMin : Reason.belowMin,
          runFormat: run.format,
          fit: run.fit,
          fitWithBorders: run.fit,
          probe: JpegProbe.fits,
          tried: st().tried,
          switches: st().switches));
      final next = items.items.where((i) => i.kind != SuggestionKind.tipPhoto).firstOrNull;
      if (next == null || !ctl().beginSwitch()) break;
      run = next.kind == SuggestionKind.formatJpeg
          ? (format: OutputFormat.jpeg, fit: run.fit)
          : (format: run.format, fit: false);
      ctl()
        ..markTried(run.format, fit: run.fit)
        ..endSwitch();
      runs.add(run);
    }
    expect(runs.toSet().length, runs.length, reason: 'no pair repeated');
    expect(st().switches, maxSwitches);
    expect(runs.length, 1 + maxSwitches);
  });

  test('double tap: a second switch while switching is a no-op (FR-24)', () {
    var starts = 0;
    void tap() {
      if (ctl().beginSwitch()) starts++;
    }

    tap();
    tap();
    expect((starts, st().switches, st().switching), (1, 1, true));
    ctl().endSwitch();
    expect(st().switching, isFalse);
  });

  test('clear() empties the list; without it the list is kept (OQ-T4, AC-7.4)', () {
    ctl()
      ..markTried(OutputFormat.png, fit: false)
      ..beginSwitch()
      ..endSwitch();
    // Back to crop or Try Fill keep the same photo and spec: no clear.
    expect(st().tried, {(format: OutputFormat.png, fit: false)});
    ctl().clear();
    expect(st().tried, isEmpty);
    expect((st().switches, st().switching), (0, false));
  });

  test('withFormat returns a copy; the typed spec still reads PNG (AC-2.4)', () {
    const typed = TargetSpec(width: 300, height: 300, minKb: 20, maxKb: 50, format: OutputFormat.png);
    final run = typed.withFormat(OutputFormat.jpeg);
    expect((typed.format, run.format), (OutputFormat.png, OutputFormat.jpeg));
    expect((run.width, run.height, run.minKb, run.maxKb), (300, 300, 20, 50));

    final px = TestPixels(2, 2, 3, Uint8List(12), hasTransparency: false);
    final r = typed.request(px, format: OutputFormat.jpeg, formatSwitched: true, probe: false);
    expect((r.format, r.formatSwitched, r.probe, r.minKb, r.maxKb), (OutputFormat.jpeg, true, false, 20, 50));
    final plain = typed.request(px);
    expect((plain.format, plain.formatSwitched, plain.probe), (OutputFormat.png, false, true));
  });

  test('the controller stores, writes and logs nothing (grep)', () {
    final src = File('lib/features/compression/presentation/suggestion_controller.dart').readAsStringSync();
    expect(src, isNot(matches(RegExp(r'shared_preferences|dart:io|File\(|debugPrint|print\(|OutcomeLog'))));
  });
}
