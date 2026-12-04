import 'dart:io';
import 'dart:ui' as ui;

import 'package:exact_size/app.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/presentation/compression_providers.dart';
import 'package:exact_size/features/compression/presentation/suggestion_controller.dart';
import 'package:exact_size/features/crop/data/preview_decoder.dart';
import 'package:exact_size/features/export/presentation/result_screen.dart';
import 'package:exact_size/features/preview/domain/measured_output.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test_support/fake_check_overrides.dart';

/// FEAT-015-T20 gate G-final (manual, not in CI): the six key states of the failure screen
/// and the two new notices, one phone screenshot each. Build with
/// `-t integration_test/feat015_gfinal_demo.dart`; pick the state by writing its name to
/// `files/demo_state` with `adb shell run-as`, then restart the activity.
/// States: probing, items, none_left, too_degraded, quality, format.
/// Debug harness only: the run states are fixed, so "Checking options" stays on screen without a
/// slow encoder; the "file" is synthetic bytes in the app cache and the preview is a painted
/// synthetic picture (no face, no signature). Nothing is saved or shared.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final f = File('${support.path}/demo_state');
  final name = f.existsSync() ? f.readAsStringSync().trim() : 'items';

  const png = TargetSpec(width: 300, height: 300, minKb: 20, maxKb: 50, format: OutputFormat.png);
  const jpeg = TargetSpec(width: 300, height: 300, maxKb: 50, format: OutputFormat.jpeg);
  final cache = await getTemporaryDirectory();
  final temp = File('${cache.path}/demo_result.jpg')..writeAsBytesSync(List.filled(48200, 1));
  CompressionSuccess success(Set<Notice> notices) =>
      CompressionSuccess(tempFilePath: temp.path, sizeBytes: 48200, format: OutputFormat.jpeg, quality: 52, notices: notices);
  CompressionFailure failure(Reason reason, {JpegProbe probe = JpegProbe.notRun, Direction dir = Direction.tooBig}) =>
      CompressionFailure(reason: reason, closestBytes: dir == Direction.tooSmall ? 15300 : 61300, direction: dir, probe: probe);

  final (spec, run, tried) = switch (name) {
    'probing' => (png, CompressionDone(failure(Reason.pngAboveMax), minKb: 20, maxKb: 50, probing: true), const SuggestionState()),
    'none_left' => (
        png,
        CompressionDone(failure(Reason.belowMin, dir: Direction.tooSmall), minKb: 20, maxKb: 50, formatSwitched: true),
        const SuggestionState(tried: {(format: OutputFormat.png, fit: false), (format: OutputFormat.jpeg, fit: false)}, switches: 1),
      ),
    'too_degraded' => (jpeg, CompressionDone(failure(Reason.tooDegraded), maxKb: 50), const SuggestionState()),
    'quality' => (jpeg, CompressionDone(success({Notice.qualityLowered}), maxKb: 50), const SuggestionState()),
    'format' => (
        png,
        CompressionDone(success({Notice.formatChanged}), minKb: 20, maxKb: 50, formatSwitched: true),
        const SuggestionState(tried: {(format: OutputFormat.png, fit: false)}, switches: 1),
      ),
    _ => (
        png,
        CompressionDone(failure(Reason.pngAboveMax, probe: JpegProbe.fits), minKb: 20, maxKb: 50),
        const SuggestionState(),
      ),
  };
  const measured = MeasuredOutput(bytes: 48200, width: 300, height: 300, format: OutputFormat.jpeg, hasAlpha: false);
  final image = await _picture(600, 600);

  runApp(ProviderScope(
    overrides: [
      ...fakeCheckOverrides(result: const Measured(measured), preview: PreviewOk(image, 1)),
      compressionControllerProvider.overrideWith(() => _Fixed(run)),
      suggestionControllerProvider.overrideWith(() => _Tried(tried)),
    ],
    child: ExactSizeApp(
      locale: const Locale('en'),
      home: ResultScreen(spec: spec, onStartOver: () {}, onEditTarget: () {}, onSwitchToJpeg: () {}),
    ),
  ));
}

/// Opaque bands with a disc: a synthetic preview.
Future<ui.Image> _picture(int w, int h) {
  final r = ui.PictureRecorder();
  final c = Canvas(r)
    ..drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFF2F6F8F))
    ..drawRect(Rect.fromLTWH(0, h * 0.6, w.toDouble(), h * 0.4), Paint()..color = const Color(0xFFE0C9A6));
  c.drawCircle(Offset(w / 2, h / 2), w * 0.3, Paint()..color = const Color(0xFF7A9E3B));
  return r.endRecording().toImage(w, h);
}

class _Fixed extends CompressionController {
  _Fixed(this.run);
  final CompressionRunState run;
  @override
  CompressionRunState build() => run;
  @override
  Future<void> cancel() async {}
}

class _Tried extends SuggestionController {
  _Tried(this.initial);
  final SuggestionState initial;
  @override
  SuggestionState build() => initial;
}
