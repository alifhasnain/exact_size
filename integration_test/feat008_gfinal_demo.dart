import 'dart:io';
import 'dart:ui' as ui;

import 'package:exact_size/app.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/presentation/compression_providers.dart';
import 'package:exact_size/features/crop/data/preview_decoder.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/presentation/crop_screen.dart';
import 'package:exact_size/features/export/presentation/result_screen.dart';
import 'package:exact_size/features/preview/domain/measured_output.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../test_support/fake_check_overrides.dart';

/// FEAT-008-T20 gate G-final (manual, not in CI): one phone screenshot per key
/// state from tech section 13, in English, with painted synthetic pictures (no
/// face, no signature). Nothing is rendered, saved or shared. Run:
///   DEVICE=[id] flutter drive --driver test_driver/push_fixtures_driver.dart \
///     --target integration_test/feat008_gfinal_demo.dart -d [id]
/// Screenshots land in build/screenshots/ (never committed).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale('en'));
  // The surface conversion does not outlive a test, so each test converts once.
  var ready = false;
  setUp(() => ready = false);

  Future<void> shot(WidgetTester tester, String name) async {
    if (!ready) {
      await binding.convertFlutterSurfaceToImage();
      ready = true;
    }
    await tester.pumpAndSettle();
    await binding.takeScreenshot('feat008_$name');
  }

  /// Quadrant colours with a disc: a synthetic preview.
  Future<ui.Image> picture(int w, int h) async {
    final r = ui.PictureRecorder();
    final c = Canvas(r);
    const colours = [Color(0xFF2F6F8F), Color(0xFF7A9E3B), Color(0xFFE0C9A6), Color(0xFF8F3F2F)];
    for (var i = 0; i < 4; i++) {
      c.drawRect(Rect.fromLTWH((i % 2) * w / 2, (i ~/ 2) * h / 2, w / 2, h / 2), Paint()..color = colours[i]);
    }
    c.drawCircle(Offset(w / 2, h / 2), (w < h ? w : h) * 0.25, Paint()..color = const Color(0xFFF2E8D5));
    return r.endRecording().toImage(w, h);
  }

  SourceInfo source(int w, int h) => SourceInfo(
      rawWidth: w, rawHeight: h, mime: 'image/jpeg', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);

  Future<void> crop(WidgetTester tester, ui.Image preview, SourceInfo info, Target target) async {
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      child: ExactSizeApp(
        locale: const Locale('en'),
        home: CropScreen(
            src: SourceHandle('file:///synthetic/never-rendered.jpg'),
            preview: preview,
            info: info,
            target: target,
            onContinue: (_) {},
            onChooseAnother: () {}),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> fit(WidgetTester tester) async {
    await tester.tap(find.text(l.fitModeFit));
    await tester.pumpAndSettle();
  }

  testWidgets('1 Fill and 2 Fit with side borders', (tester) async {
    await crop(tester, await picture(768, 1024), source(3000, 4000), const Target(400, 300));
    await shot(tester, '1_fill');
    await fit(tester);
    await shot(tester, '2_fit_sides');
  });

  testWidgets('3 Fit top/bottom with the small-share dialog', (tester) async {
    await crop(tester, await picture(2048, 154), source(4000, 300), const Target(300, 300));
    await fit(tester);
    final go = find.widgetWithText(FilledButton, l.cropButtonContinue);
    await tester.ensureVisible(go);
    await tester.pumpAndSettle();
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await shot(tester, '3_fit_small_dialog');
  });

  testWidgets('4 Fit with the same shape', (tester) async {
    await crop(tester, await picture(1024, 768), source(4000, 3000), const Target(400, 300));
    await fit(tester);
    await shot(tester, '4_same_shape');
  });

  testWidgets('5 result with the borders notice', (tester) async {
    final cache = await getTemporaryDirectory();
    final temp = File('${cache.path}/feat008_demo_result.jpg')..writeAsBytesSync(List.filled(41800, 1));
    addTearDown(temp.deleteSync);
    // The output preview: white side borders around the synthetic picture.
    final r = ui.PictureRecorder();
    final c = Canvas(r)..drawRect(const Rect.fromLTWH(0, 0, 400, 300), Paint()..color = const Color(0xFFFFFFFF));
    c.drawImage(await picture(225, 300), const Offset(87, 0), Paint());
    final out = await r.endRecording().toImage(400, 300);
    const measured = MeasuredOutput(bytes: 41800, width: 400, height: 300, format: OutputFormat.jpeg, hasAlpha: false);
    final run = CompressionDone(
        CompressionSuccess(tempFilePath: temp.path, sizeBytes: 41800, format: OutputFormat.jpeg, quality: 80, notices: {Notice.bordersAdded}),
        maxKb: 50);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...fakeCheckOverrides(result: const Measured(measured), preview: PreviewOk(out, 1)),
        compressionControllerProvider.overrideWith(() => _Fixed(run)),
      ],
      child: ExactSizeApp(
        locale: const Locale('en'),
        home: ResultScreen(
            spec: const TargetSpec(width: 400, height: 300, maxKb: 50, format: OutputFormat.jpeg),
            onStartOver: () {},
            onEditTarget: () {},
            onSwitchToJpeg: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    // The notice is the point of this state: bring it into view.
    await tester.ensureVisible(find.text(l.noticeFitBorders));
    await tester.pumpAndSettle();
    await shot(tester, '5_result_borders');
  });
}

class _Fixed extends CompressionController {
  _Fixed(this.run);
  final CompressionRunState run;
  @override
  CompressionRunState build() => run;
  @override
  Future<void> cancel() async {}
}
