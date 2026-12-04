import 'dart:ui' as ui;

import 'package:exact_size/app.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:exact_size/features/crop/presentation/crop_canvas.dart';
import 'package:exact_size/features/crop/presentation/crop_screen.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// FEAT-008-T19 (NFR-1, information only; 300 ms best effort, tech section 9):
/// Fill/Fit toggle on a synthetic 2048 px preview of a 12 MP portrait into a
/// landscape target (borders at the sides). Time from the tap to the settled
/// frame, 20 toggles. Not named *_test.dart; run in profile mode:
///   flutter drive --profile --driver=test_driver/integration_test.dart \
///     --target=integration_test/fit_toggle_timing.dart -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Fill/Fit toggle: tap to settled frame', (tester) async {
    final r = ui.PictureRecorder();
    Canvas(r).drawRect(
      const Rect.fromLTWH(0, 0, 1536, 2048),
      Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(1536, 2048), [const Color(0xFF9EC5E8), const Color(0xFF34495E)]),
    );
    final preview = await r.endRecording().toImage(1536, 2048);
    const info = SourceInfo(
        rawWidth: 3000, rawHeight: 4000, mime: 'image/jpeg', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);
    await tester.pumpWidget(ProviderScope(
      child: ExactSizeApp(
        locale: const Locale('en'),
        home: CropScreen(
            src: SourceHandle('file:///synthetic/never-rendered.jpg'),
            preview: preview,
            info: info,
            target: const Target(1200, 900),
            onContinue: (_) {},
            onChooseAnother: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('en'));
    final ms = <int>[];
    // Frame timings from the engine (no VM service needed, so it runs on any device).
    final frames = <ui.FrameTiming>[];
    void collect(List<ui.FrameTiming> t) => frames.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);
    final first = <int>[];
    for (var i = 0; i < 20; i++) {
      final sw = Stopwatch()..start();
      await tester.tap(find.text(i.isEven ? l.fitModeFit : l.fitModeFill));
      // First frame that paints the new mode (the repaint the 300 ms budget is about).
      while ((tester.widget<CropCanvas>(find.byType(CropCanvas)).fit != null) != i.isEven) {
        await tester.pump();
      }
      first.add(sw.elapsedMilliseconds);
      await tester.pumpAndSettle(); // and the segment animation settles
      ms.add(sw.elapsedMilliseconds);
    }
    first.sort();
    await tester.pump(const Duration(milliseconds: 500)); // flush the last timings batch
    SchedulerBinding.instance.removeTimingsCallback(collect);
    ms.sort();
    int p90(List<int> v) => (v..sort())[(v.length * 9) ~/ 10];
    final build = frames.map((f) => f.buildDuration.inMicroseconds).toList();
    final raster = frames.map((f) => f.rasterDuration.inMicroseconds).toList();
    // ignore: avoid_print
    print('FEAT-008 toggle first frame median ${first[first.length ~/ 2]}ms max ${first.last}ms; settled median ${ms[ms.length ~/ 2]}ms p90 ${ms[(ms.length * 9) ~/ 10]}ms max ${ms.last}ms; '
        'frames ${frames.length} build p90 ${p90(build) ~/ 1000}ms raster p90 ${p90(raster) ~/ 1000}ms');
    preview.dispose();
  });
}
