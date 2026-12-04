import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:exact_size/features/crop/presentation/crop_controller.dart';
import 'package:exact_size/features/crop/presentation/crop_messages.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:exact_size/ui/booth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'crop_screen_test.dart' show fakeRender, pumpScreen, source;

/// FEAT-008-T17 (FR-21, FR-22, NFR-9, AC-6.1 to AC-6.3): one confirmation that
/// lists every reason, and one render per Continue. Synthetic sizes only.
void main() {
  final l = lookupAppLocalizations(const Locale('en'));
  final m = CropMessages(l);
  final continueKey = find.widgetWithText(FilledButton, 'Continue');

  Future<void> fit(WidgetTester tester) async {
    await tester.tap(find.text(l.fitModeFit));
    await tester.pumpAndSettle();
  }

  Future<void> tapContinue(WidgetTester tester) async {
    await tester.ensureVisible(continueKey);
    await tester.tap(continueKey);
    await tester.pumpAndSettle();
  }

  Finder inDialog(Finder f) => find.descendant(of: find.byType(AlertDialog), matching: f);
  Finder paragraphs() => find.descendant(of: find.byType(AlertDialog), matching: find.byType(Text));

  testWidgets('AC-6.1: small share alone (8%), one action pair; Continue anyway renders Fit', (tester) async {
    final log = <RenderRequest>[];
    const t = Target(300, 300);
    await pumpScreen(tester, source(4000, 300), t, render: fakeRender(log: log));
    await fit(tester);
    final layout = FitMath.layout(4000, 300, t);
    expect((layout.w, layout.h, layout.percent), (300, 23, 8));
    await tapContinue(tester);
    expect(find.text(m.fitSmall(layout)), findsOneWidget);
    expect(inDialog(find.textContaining('8%')), findsOneWidget);
    expect(find.text(m.confirmEnlarge(0.075)), findsNothing);
    expect(find.text(l.cropButtonContinueAnyway), findsOneWidget);
    expect(log, isEmpty);
    await tester.tap(find.text(l.cropButtonContinueAnyway));
    await tester.pumpAndSettle();
    expect(log.single.mode, FitMode.fit);
    expect(log.single.target, t);
  });

  testWidgets('strong enlargement alone in Fit (content scale 3.0, share 90%)', (tester) async {
    final log = <RenderRequest>[];
    await pumpScreen(tester, source(100, 90), const Target(300, 300), render: fakeRender(log: log));
    await fit(tester);
    await tapContinue(tester);
    expect(paragraphs(), findsNWidgets(3)); // one paragraph + two action labels
    expect(find.text(m.confirmEnlarge(3.0)), findsOneWidget);
    expect(inDialog(find.textContaining('90%')), findsNothing, reason: 'not small');
    await tester.tap(find.text(l.cropButtonChooseAnother));
    await tester.pumpAndSettle();
    expect(log, isEmpty);
  });

  testWidgets('AC-6.2: 2×100 into 300×300 lists 2% and 3.0× in one dialog with one Continue anyway', (tester) async {
    final log = <RenderRequest>[];
    var other = 0;
    const t = Target(300, 300);
    final c = await pumpScreen(tester, source(2, 100), t, render: fakeRender(log: log), onChooseAnother: () => other++);
    await fit(tester);
    final layout = FitMath.layout(2, 100, t);
    expect((layout.w, layout.h, layout.percent), (6, 300, 2));
    await tapContinue(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    final small = m.fitSmall(layout), enlarge = m.confirmEnlarge(3.0);
    expect(small, contains('2%'));
    // The content scale is 3.0; FEAT-002's factor format ('#,##0.#') prints it as 3.
    expect(c.read(cropControllerProvider)!.upscaleFactor, 3.0);
    expect(enlarge, contains('3\u2069×'));
    expect(find.text(small), findsOneWidget);
    expect(find.text(enlarge), findsOneWidget);
    // Small first, then the enlargement line that ends with the one question.
    expect(tester.getTopLeft(find.text(small)).dy, lessThan(tester.getTopLeft(find.text(enlarge)).dy));
    expect(find.text(l.cropButtonContinueAnyway), findsOneWidget);
    await tester.tap(find.text(l.cropButtonChooseAnother));
    await tester.pumpAndSettle();
    expect((other, log.length), (1, 0));
    await tapContinue(tester);
    await tester.tap(find.text(l.cropButtonContinueAnyway));
    await tester.pumpAndSettle();
    expect(log.single.mode, FitMode.fit);
  });

  testWidgets('AC-6.3: 4:3 into 1000×10 reads 1%, confirms, renders exactly 1000×10', (tester) async {
    final log = <RenderRequest>[];
    PixelBuffer? got;
    const t = Target(1000, 10);
    await pumpScreen(tester, source(4000, 3000), t, render: fakeRender(log: log), onContinue: (p) => got = p);
    await fit(tester);
    final layout = FitMath.layout(4000, 3000, t);
    expect(layout.percent, 1);
    await tapContinue(tester);
    expect(find.text(m.fitSmall(layout)), findsOneWidget);
    await tester.tap(find.text(l.cropButtonContinueAnyway));
    await tester.pumpAndSettle();
    expect((log.single.mode, log.single.target), (FitMode.fit, t));
    expect((got?.width, got?.height), (1000, 10));
  });

  testWidgets('no reason: Fit goes straight to one render, no dialog', (tester) async {
    final log = <RenderRequest>[];
    await pumpScreen(tester, source(3000, 4000), const Target(400, 300), render: fakeRender(log: log));
    await fit(tester);
    await tapContinue(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(log.single.mode, FitMode.fit);
  });

  testWidgets('NFR-9: a double tap on Continue in Fit starts one render', (tester) async {
    final log = <RenderRequest>[];
    await pumpScreen(tester, source(3000, 4000), const Target(400, 300),
        render: fakeRender(log: log, delay: const Duration(milliseconds: 100)));
    await fit(tester);
    await tester.ensureVisible(continueKey);
    await tester.tap(continueKey);
    await tester.tap(continueKey, warnIfMissed: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(log, hasLength(1));
  });

  testWidgets('NFR-9: 20 toggles, then a double tap: one render in the last mode', (tester) async {
    final log = <RenderRequest>[];
    await pumpScreen(tester, source(3000, 4000), const Target(400, 300),
        render: fakeRender(log: log, delay: const Duration(milliseconds: 100)));
    for (var i = 0; i < 20; i++) {
      await tester.tap(find.text(i.isEven ? l.fitModeFit : l.fitModeFill));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(continueKey);
    await tester.tap(continueKey);
    await tester.tap(continueKey, warnIfMissed: false);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(log, hasLength(1));
    expect(log.single.mode, FitMode.fill);
  });

  group('booth dialog (PO 2026-12-04, impeccable polish)', () {
    testWidgets('plate card, reason icons, stacked 48 dp keys; guidelines pass', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, source(2, 100), const Target(300, 300));
      await fit(tester);
      await tapContinue(tester);
      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.backgroundColor, Booth.plate);
      expect(inDialog(find.byIcon(Icons.border_outer)), findsOneWidget);
      expect(inDialog(find.byIcon(Icons.warning_amber_rounded)), findsOneWidget);
      final other = tester.getRect(find.text(l.cropButtonChooseAnother)), go = tester.getRect(find.text(l.cropButtonContinueAnyway));
      expect(other.top, lessThan(go.top), reason: 'stacked, Choose another first');
      for (final b in [find.byType(FilledButton), find.byType(OutlinedButton)]) {
        expect(tester.getSize(inDialog(b)).height, greaterThanOrEqualTo(48));
      }
      expect(tester.widget<FilledButton>(inDialog(find.byType(FilledButton))).style?.backgroundColor?.resolve({}),
          isNot(Booth.flash), reason: 'amber stays reserved for Continue');
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    for (final lang in ['ar', 'hi']) {
      testWidgets('$lang at 360x640 and 200%: both reasons and both keys fit, no overflow', (tester) async {
        final ll = lookupAppLocalizations(Locale(lang));
        await pumpScreen(tester, source(2, 100), const Target(300, 300), locale: Locale(lang), textScale: 2);
        tester.view.physicalSize = const Size(360, 640);
        await tester.pumpAndSettle();
        await tester.tap(find.text(ll.fitModeFit));
        await tester.pumpAndSettle();
        final go = find.widgetWithText(FilledButton, ll.cropButtonContinue);
        await tester.ensureVisible(go);
        await tester.pumpAndSettle();
        await tester.tap(go);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(ll.cropButtonContinueAnyway));
        await tester.pumpAndSettle();
        await tester.tap(find.text(ll.cropButtonContinueAnyway));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      });
    }
  });
}
