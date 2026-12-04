import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:exact_size/features/crop/presentation/crop_canvas.dart';
import 'package:exact_size/features/crop/presentation/crop_controller.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../test_support/tolerant_golden_comparator.dart';
import 'crop_screen_test.dart' show pumpScreen, source;

/// Synthetic preview: four quadrant colours (no face, no signature).
Future<ui.Image> quadrants(WidgetTester tester, int w, int h, {required bool dark}) async => (await tester.runAsync(() {
      final r = ui.PictureRecorder();
      final c = Canvas(r);
      final colours = dark
          ? const [Color(0xFF1B2430), Color(0xFF2E3B2A), Color(0xFF3A2420), Color(0xFF202020)]
          : const [Color(0xFFF4E4C8), Color(0xFFDCEBF5), Color(0xFFE8F2DC), Color(0xFFFFF6D8)];
      for (var i = 0; i < 4; i++) {
        c.drawRect(Rect.fromLTWH((i % 2) * w / 2, (i ~/ 2) * h / 2, w / 2, h / 2), Paint()..color = colours[i]);
      }
      return r.endRecording().toImage(w, h);
    }))!;

/// FEAT-008-T15 (FR-16, FR-7, FR-17, FR-31): the Fit paint of the crop canvas and print.
void main() {
  const box = Size(360, 420);

  Future<void> pumpCanvas(WidgetTester tester, ui.Image img, SourceInfo info, Target t,
      {FitLayout? fit, int turns = 0, TextDirection dir = TextDirection.ltr}) async {
    tester.view
      ..physicalSize = box
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(
      textDirection: dir,
      child: Center(
        child: RepaintBoundary(
          child: SizedBox.fromSize(
            size: box,
            child: CropCanvas(
              preview: img,
              info: info,
              target: t,
              crop: CropMath.initial(info, t, quarterTurns: turns),
              onDrag: (_, _) {},
              onPinch: (_, _, _) {},
              onHandle: (_, _, _) {},
              handleLabel: (c) => c.name,
              fit: fit,
            ),
          ),
        ),
      ),
    ));
  }

  Future<Uint8List> pixels(WidgetTester tester) async => (await tester.runAsync(() async {
        final img = await captureImage(find.byType(RepaintBoundary).first.evaluate().single);
        return (await img.toByteData())!.buffer.asUint8List();
      }))!;

  group('goldens (360x420)', () {
    setUpAll(() => useTolerantGoldens(tolerance: 0.01));
    final portrait = source(300, 400), wide = source(400, 300);

    testWidgets('Fill, light photo (new reference; Fill paint unchanged)', (tester) async {
      await pumpCanvas(tester, await quadrants(tester, 75, 100, dark: false), portrait, const Target(300, 300));
      await expectLater(find.byType(CropCanvas), matchesGoldenFile('goldens/canvas_fill_light.png'));
    });
    testWidgets('Fit, light photo: side borders', (tester) async {
      const t = Target(400, 300);
      await pumpCanvas(tester, await quadrants(tester, 75, 100, dark: false), portrait, t, fit: FitMath.layout(300, 400, t));
      await expectLater(find.byType(CropCanvas), matchesGoldenFile('goldens/canvas_fit_light.png'));
    });
    testWidgets('Fit, dark photo: top and bottom borders', (tester) async {
      const t = Target(300, 300);
      await pumpCanvas(tester, await quadrants(tester, 100, 75, dark: true), wide, t, fit: FitMath.layout(400, 300, t));
      await expectLater(find.byType(CropCanvas), matchesGoldenFile('goldens/canvas_fit_dark.png'));
    });
    testWidgets('Fit, extreme ratio 1000x10 (frame layout unchanged)', (tester) async {
      const t = Target(1000, 10);
      await pumpCanvas(tester, await quadrants(tester, 100, 75, dark: false), wide, t, fit: FitMath.layout(400, 300, t));
      await expectLater(find.byType(CropCanvas), matchesGoldenFile('goldens/canvas_fit_extreme.png'));
    });
  });

  testWidgets('FR-7: RTL paints the same pixels as LTR in Fit', (tester) async {
    const t = Target(400, 300);
    final img = await quadrants(tester, 75, 100, dark: false);
    await pumpCanvas(tester, img, source(300, 400), t, fit: FitMath.layout(300, 400, t));
    final ltr = await pixels(tester);
    await pumpCanvas(tester, img, source(300, 400), t, fit: FitMath.layout(300, 400, t), dir: TextDirection.rtl);
    expect(await pixels(tester), ltr);
  });

  testWidgets('the white paper shows where the borders go; the frame layout is the Fill one', (tester) async {
    const t = Target(400, 300);
    await pumpCanvas(tester, await quadrants(tester, 75, 100, dark: true), source(300, 400), t, fit: FitMath.layout(300, 400, t));
    final frame = CropFrameLayout.of(box, t).frame;
    final px = await pixels(tester);
    List<int> at(double x, double y) {
      final o = (y.floor() * box.width.toInt() + x.floor()) * 4;
      return px.sublist(o, o + 3);
    }

    expect(at(frame.left + 4, frame.center.dy), [255, 255, 255], reason: 'left border');
    expect(at(frame.right - 4, frame.center.dy), [255, 255, 255], reason: 'right border');
    expect(at(frame.center.dx, frame.center.dy), isNot([255, 255, 255]), reason: 'the image');
  });

  testWidgets('no handle labels or gestures in Fit; Fill keeps its four handles', (tester) async {
    final handle = tester.ensureSemantics();
    const t = Target(400, 300);
    final img = await quadrants(tester, 75, 100, dark: false);
    await pumpCanvas(tester, img, source(300, 400), t);
    expect(find.byType(GestureDetector), findsOneWidget);
    expect(find.bySemanticsLabel('topLeft'), findsOneWidget);
    await pumpCanvas(tester, img, source(300, 400), t, fit: FitMath.layout(300, 400, t));
    expect(find.descendant(of: find.byType(CropCanvas), matching: find.byType(GestureDetector)), findsNothing);
    expect(find.bySemanticsLabel('topLeft'), findsNothing);
    handle.dispose();
  });

  testWidgets('the screen: Fit label, no move or zoom actions, live update on toggle, rotate and target change',
      (tester) async {
    final handle = tester.ensureSemantics();
    final info = source(3000, 4000);
    final container = await pumpScreen(tester, info, const Target(400, 300));
    final c = container.read(cropControllerProvider.notifier);
    final l = lookupAppLocalizations(const Locale('en'));
    CropCanvas canvas() => tester.widget(find.byType(CropCanvas));
    expect(canvas().fit, isNull);

    c.setMode(FitMode.fit);
    await tester.pump();
    expect(canvas().fit!.axis, BorderAxis.sides);
    final node = tester.getSemantics(find.byType(CropCanvas));
    expect(node.label, contains(l.fitCropAreaLabel('\u2068400\u2069', '\u2068300\u2069')));
    final data = node.getSemanticsData();
    expect(data.customSemanticsActionIds ?? const <int>[], isEmpty);
    expect(data.hasAction(SemanticsAction.customAction), isFalse);

    c.perform(CropAction.rotateClockwise);
    await tester.pump();
    expect(canvas().fit!.hasBorders, isFalse, reason: '4000x3000 after the turn fills 400x300');
    expect(tester.getSemantics(find.byType(CropCanvas)).label, contains(l.fitSameShape));

    c.setMode(FitMode.fill);
    await tester.pump();
    expect(canvas().fit, isNull);
    handle.dispose();
  });

  testWidgets('target change repaints the Fit canvas', (tester) async {
    final img = await quadrants(tester, 75, 100, dark: false);
    final info = source(300, 400);
    await pumpCanvas(tester, img, info, const Target(400, 300), fit: FitMath.layout(300, 400, const Target(400, 300)));
    final a = await pixels(tester);
    await pumpCanvas(tester, img, info, const Target(100, 300), fit: FitMath.layout(300, 400, const Target(100, 300)));
    expect(await pixels(tester), isNot(a));
  });

  testWidgets('the print shows the Fit paper too', (tester) async {
    const t = Target(400, 300);
    final img = await quadrants(tester, 75, 100, dark: true);
    final info = source(300, 400);
    tester.view
      ..physicalSize = const Size(100, 100)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Center(
      child: RepaintBoundary(
        child: CropPrint(preview: img, info: info, target: t, crop: CropMath.initial(info, t), fit: FitMath.layout(300, 400, t)),
      ),
    ));
    final (px, w) = (await tester.runAsync(() async {
      final img = await captureImage(find.byType(RepaintBoundary).first.evaluate().single);
      return ((await img.toByteData())!.buffer.asUint8List(), img.width);
    }))!;
    final origin = tester.getTopLeft(find.byType(RepaintBoundary).first);
    final r = tester.getRect(find.byType(CustomPaint).last).shift(-origin);
    final o = (r.center.dy.floor() * w + (r.left + 2).floor()) * 4;
    expect(px.sublist(o, o + 3), [255, 255, 255], reason: 'side border in the print');
  });
}
