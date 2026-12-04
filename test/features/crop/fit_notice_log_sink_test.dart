import 'dart:io';
import 'dart:math';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/memory_preflight.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/outcome_log.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/compression/presentation/outcome_messages.dart';
import 'package:exact_size/features/crop/data/crop_outcome_log.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:exact_size/features/export/domain/export_name.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/compression_runner_cases.dart';

/// Lines a crop plus compression run may log: enum names and codes only.
final _enumOnly = RegExp(r'^exactsize\.(crop outcome=[A-Z_]+'
    r'|compression outcome=[A-Z_]+( format=(jpeg|png))?( notices=[a-zA-Z,]+)?)$');

/// FEAT-008 FR-34: no mode, border, percent, rect or geometry digit in any line.
List<String> leaks(Iterable<String> lines) => [
      for (final l in lines)
        if (!_enumOnly.hasMatch(l) || RegExp(r'[0-9%]|fit|fill|border|mode|rect|share', caseSensitive: false).hasMatch(l))
          l,
    ];

/// The buffer the renderer hands over in Fit (FEAT-008-T05): white W×H with
/// synthetic content in the layout's rect, plus the Fit fields.
NativePixelBuffer fitBuffer(int sw, int sh, Target t) {
  final l = FitMath.layout(sw, sh, t);
  final content = syntheticBuffer(l.w, l.h);
  final b = NativePixelBuffer.allocate(width: t.width, height: t.height, channels: 3, hasTransparency: false);
  b.bytes.fillRange(0, t.width * t.height * 3, 255);
  for (var y = 0; y < l.h; y++) {
    b.bytes.setRange(((l.y + y) * t.width + l.x) * 3, ((l.y + y) * t.width + l.x + l.w) * 3, content.bytes, y * l.w * 3);
  }
  content.free();
  return b
    ..mode = FitMode.fit
    ..contentRect = (x: l.x, y: l.y, w: l.w, h: l.h)
    ..contentShare = l.share;
}

/// FEAT-008-T13 (FR-24, FR-27, FR-28, FR-34, AC-8.2, AC-8.3, AC-11.3, NFR-7).
void main() {
  late Directory cache;
  late CompressionService service;
  final wrapper = <String>[], cropLines = <String>[], printed = <String>[];
  setUp(() {
    cache = Directory.systemTemp.createTempSync('exactsize_f008_t13_');
    wrapper.clear();
    cropLines.clear();
    printed.clear();
    service = CompressionService(
        CompressionRunner(preflight: MemoryPreflight(readMeminfo: () async => null)), TempFiles(cache), OutcomeLog(wrapper.add));
  });
  tearDown(() => cache.deleteSync(recursive: true));

  test('the leak check catches a planted mode, border notice, percent or rect', () {
    expect(leaks(['exactsize.compression outcome=SUCCESS format=jpeg notices=paddingAdded']), isEmpty);
    expect(leaks(['exactsize.crop outcome=SUCCESS']), isEmpty);
    expect(leaks(['exactsize.crop outcome=SUCCESS mode=fit']), isNotEmpty);
    expect(leaks(['exactsize.compression outcome=SUCCESS format=jpeg notices=bordersAdded']), isNotEmpty);
    expect(leaks(['exactsize.crop outcome=SUCCESS share=8%']), isNotEmpty);
    expect(leaks(['exactsize.crop outcome=SUCCESS rect=0,138,300,23']), isNotEmpty);
  });

  test('a full Fit run logs enum-only lines through every sink; the notice shows but is never logged', () async {
    final oldPrint = debugPrint;
    debugPrint = (String? m, {int? wrapWidth}) => printed.add(m ?? '');
    addTearDown(() => debugPrint = oldPrint);
    final cropLog = CropOutcomeLog(cropLines.add);
    final viaDebugPrint =
        CompressionService(CompressionRunner(preflight: MemoryPreflight(readMeminfo: () async => null)), TempFiles(cache));
    final m = OutcomeMessages(lookupAppLocalizations(const Locale('en')));

    final shown = <String>[];
    for (final (sw, sh, t, format, minKb, maxKb) in [
      (4000, 300, const Target(300, 300), OutputFormat.jpeg, null, 30),
      (2, 100, const Target(300, 300), OutputFormat.png, null, 200),
      (3000, 4000, const Target(400, 300), OutputFormat.jpeg, 40, 60),
    ]) {
      cropLog.success(); // the renderer's own line for this render
      final r = await service.compress(CompressionRequest(pixels: fitBuffer(sw, sh, t), minKb: minKb, maxKb: maxKb, format: format));
      expect(r, isA<CompressionSuccess>(), reason: '${sw}x$sh');
      final notices = (r as CompressionSuccess).notices;
      expect(notices, contains(Notice.bordersAdded));
      shown.addAll(notices.map(m.notice));
    }
    await viaDebugPrint.compress(
        CompressionRequest(pixels: fitBuffer(4000, 300, const Target(300, 300)), maxKb: 30, format: OutputFormat.jpeg));

    expect(shown, contains('White borders were added to keep your whole image.'));
    expect(printed, isNotEmpty);
    for (final lines in [wrapper, cropLines, printed]) {
      expect(leaks(lines), isEmpty, reason: lines.join('\n'));
    }
    // A planted log of the mode fails the same check.
    expect(leaks([...wrapper, 'exactsize.compression outcome=SUCCESS format=jpeg mode=fit']), isNotEmpty);
  });

  test('AC-8.2: a padded Fit JPEG carries both the byte-padding and the borders notice (FR-28)', () async {
    final r = await service.compress(CompressionRequest(
        pixels: fitBuffer(4000, 300, const Target(300, 300)), minKb: 40, maxKb: 60, format: OutputFormat.jpeg));
    expect((r as CompressionSuccess).notices, containsAll({Notice.paddingAdded, Notice.bordersAdded}));
    expect(r.paddingBytes, greaterThan(0));
    expect(wrapper.single, 'exactsize.compression outcome=SUCCESS format=jpeg notices=paddingAdded');
  });

  test('a Fill run and a Fit run without borders add no bordersAdded', () async {
    final fill = await service.compress(CompressionRequest(pixels: syntheticBuffer(300, 300), maxKb: 30, format: OutputFormat.jpeg));
    expect((fill as CompressionSuccess).notices, isNot(contains(Notice.bordersAdded)));
    final same = await service.compress(
        CompressionRequest(pixels: fitBuffer(800, 600, const Target(400, 300)), maxKb: 40, format: OutputFormat.jpeg));
    expect((same as CompressionSuccess).notices, isNot(contains(Notice.bordersAdded)));
  });

  test('a failed Fit run carries bordersAdded for the Fill suggestion; the log never shows it (FEAT-015-T21)', () async {
    final r = await service.compress(
        CompressionRequest(pixels: fitBuffer(4000, 3000, const Target(1200, 1200)), maxKb: 1, format: OutputFormat.png));
    expect(r, isA<CompressionFailure>());
    expect((r as CompressionFailure).notices, contains(Notice.bordersAdded));
    expect(wrapper, isNotEmpty, reason: 'the failure was logged');
    expect(leaks(wrapper), isEmpty);
  });

  test('AC-8.3: the Fit export name has no mode', () {
    final name = ExportName.generate(300, 300, OutputFormat.jpeg, Random.secure());
    expect(name, matches(ExportName.pattern));
    expect(name, isNot(matches(RegExp('fit|fill|border', caseSensitive: false))));
  });
}
