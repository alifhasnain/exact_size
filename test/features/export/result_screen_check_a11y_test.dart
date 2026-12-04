import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:exact_size/app.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/presentation/compression_providers.dart';
import 'package:exact_size/features/crop/data/preview_decoder.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart' as crop show Reason;
import 'package:exact_size/features/export/data/export_outcome_log.dart';
import 'package:exact_size/features/export/data/share_copies.dart';
import 'package:exact_size/features/export/presentation/export_controller.dart';
import 'package:exact_size/features/export/presentation/export_panel.dart';
import 'package:exact_size/features/export/presentation/result_screen.dart';
import 'package:exact_size/features/preview/domain/measured_output.dart';
import 'package:exact_size/features/preview/presentation/check_messages.dart';
import 'package:exact_size/features/preview/presentation/spec_check_view.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:exact_size/ui/booth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../test_support/fake_check_overrides.dart';
import '../../../test_support/fake_export_bridge.dart';
import '../../../test_support/tolerant_golden_comparator.dart';

class _Done extends CompressionController {
  _Done(this.result);
  final CompressionSuccess result;
  @override
  CompressionRunState build() => CompressionDone(result, maxKb: 50);
  @override
  Future<void> cancel() async {}
}

/// [fit]: FEAT-008-T14, a Fit output with white borders top and bottom.
enum _State { matches, matchesPng, unavailable, mismatch, unreadable, fit }

/// A synthetic picture (no face, no signature): opaque bands, or a disc on transparency.
/// [fit]: the same bands in the middle quarter-to-three-quarters, white above and below.
Future<ui.Image> _picture(int w, int h, {required bool alpha, bool fit = false}) {
  final r = ui.PictureRecorder();
  final c = Canvas(r);
  if (fit) {
    c.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFFFFFFFF));
    c.drawRect(Rect.fromLTWH(0, h * 0.25, w.toDouble(), h * 0.5), Paint()..color = const Color(0xFF2F6F8F));
    c.drawRect(Rect.fromLTWH(0, h * 0.55, w.toDouble(), h * 0.2), Paint()..color = const Color(0xFFE0C9A6));
    return r.endRecording().toImage(w, h);
  }
  final size = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  if (!alpha) {
    c.drawRect(size, Paint()..color = const Color(0xFF2F6F8F));
    c.drawRect(Rect.fromLTWH(0, h * 0.6, w.toDouble(), h * 0.4), Paint()..color = const Color(0xFFE0C9A6));
  }
  c.drawCircle(size.center, w * 0.3, Paint()..color = const Color(0xFF7A9E3B));
  return r.endRecording().toImage(w, h);
}

/// FEAT-006-T14: accessibility, 200% font, RTL and goldens of the check states (G1 design).
void main() {
  late Directory tmp;
  late FakeExportBridge bridge;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('result_check_a11y');
    bridge = FakeExportBridge();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<void> pump(WidgetTester tester, _State state, {Locale locale = const Locale('en'), double textScale = 1}) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final png = state == _State.matchesPng;
    final format = png ? OutputFormat.png : OutputFormat.jpeg;
    final temp = File('${tmp.path}/[PLACEHOLDER].${png ? 'png' : 'jpg'}')..writeAsBytesSync(List.filled(48200, 1));
    final success = CompressionSuccess(
      tempFilePath: temp.path,
      sizeBytes: 48200,
      format: format,
      notices: switch (state) {
        _State.matches => const {Notice.paddingAdded},
        _State.fit => const {Notice.bordersAdded, Notice.paddingAdded},
        _ => const {},
      },
    );
    final image = await tester.runAsync(() => _picture(60, 60, alpha: png, fit: state == _State.fit));
    final measured = MeasuredOutput(
        bytes: state == _State.mismatch ? 50001 : 48200, width: 300, height: 300, format: format, hasAlpha: png);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...fakeCheckOverrides(
          result: state == _State.unreadable ? const Unreadable() : Measured(measured),
          preview: state == _State.unavailable ? const PreviewErr(crop.Reason.outOfMemoryHandled) : PreviewOk(image!, 1),
        ),
        compressionControllerProvider.overrideWith(() => _Done(success)),
        exportBridgeProvider.overrideWithValue(bridge),
        shareCopiesProvider.overrideWithValue(ShareCopies(TempFiles(tmp, folder: 'exactsize_share'))),
        exportLogProvider.overrideWithValue(ExportOutcomeLog((_) {})),
      ],
      child: ExactSizeApp(
        locale: locale,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: ResultScreen(
              spec: TargetSpec(width: 300, height: 300, minKb: 20, maxKb: 50, format: format),
              onStartOver: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  // FEAT-008-T14 (FR-23, FR-24, FR-25, AC-4.2, AC-4.3).
  testWidgets('Fit: "Matches" with three rows; the borders notice and caveat come before Save and Share', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _State.fit);
    final l = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l.checkMatches), findsOneWidget);
    expect(tester.widgetList(find.byWidgetPredicate((w) => w is Semantics && w.excludeSemantics)), hasLength(3));
    final notice = find.text(l.noticeFitBorders), padding = find.text(l.noticePaddingAdded), caveat = find.text(l.checkCaveat);
    expect(notice, findsOneWidget);
    final panelTop = tester.getTopLeft(find.byType(ExportPanel)).dy;
    expect(tester.getTopLeft(notice).dy, lessThan(tester.getTopLeft(padding).dy), reason: 'design.md order');
    expect(tester.getTopLeft(caveat).dy, lessThan(panelTop));
    expect(tester.getTopLeft(notice).dy, lessThan(panelTop));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  test('OQ-T7: the preview outline on the plate is at least 3:1', () {
    double lum(Color c) {
      double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
    }

    final o = previewOutline, p = Booth.plate;
    final mixed = Color.from(alpha: 1, red: o.r * o.a + p.r * (1 - o.a), green: o.g * o.a + p.g * (1 - o.a), blue: o.b * o.a + p.b * (1 - o.a));
    final (a, b) = (lum(mixed), lum(p));
    expect((math.max(a, b) + 0.05) / (math.min(a, b) + 0.05), greaterThanOrEqualTo(3));
    expect(o.a, closeTo(0.5, 0.01));
  });

  for (final s in [_State.matches, _State.mismatch, _State.unreadable]) {
    testWidgets('${s.name}: tap targets, labels and text contrast meet the guidelines (NFR-2)', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, s);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }

  testWidgets('one live region for the verdict besides the panel; each row reads as its sentence (AC-8.2)', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _State.matches);
    final live = find.byWidgetPredicate((w) => w is Semantics && (w.properties.liveRegion ?? false));
    final verdict = live.evaluate().where((e) => find.descendant(of: find.byWidget(e.widget), matching: find.text('Matches your target')).evaluate().isNotEmpty);
    expect(verdict, hasLength(1));
    expect(live, findsNWidgets(2), reason: 'the verdict and the panel message region');

    final l = lookupAppLocalizations(const Locale('en'));
    final rows = tester.widgetList<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.excludeSemantics)).toList();
    expect(rows, hasLength(3));
    final m = CheckMessages(l);
    expect(rows.first.properties.label, m.rowSentence(l.checkLabelPixels, m.pixels(300, 300), m.pixels(300, 300), true));
    for (final r in rows) {
      final node = tester.getSemantics(find.byWidget(r));
      expect(node.label, r.properties.label);
    }
    handle.dispose();
  });

  testWidgets('ar: RTL, mirrored rows, values in LTR isolates, digits 0-9 (AC-8.3)', (tester) async {
    await pump(tester, _State.matches, locale: const Locale('ar'));
    expect(Directionality.of(tester.element(find.byType(ResultScreen))), TextDirection.rtl);
    final l = lookupAppLocalizations(const Locale('ar'));
    // Mirrored: the row label starts at the right edge of the slip (page 24 + slip 16 padding).
    expect(tester.getRect(find.text(l.checkLabelPixels)).right, closeTo(360 - 24 - 16, 0.5));
    expect(tester.getRect(find.text(l.checkTarget).first).right, closeTo(360 - 24 - 16, 0.5));
    // The spec slip's values (prose such as the caveat may name KB as a word).
    for (final t in tester.widgetList<Text>(find.descendant(of: find.byType(SpecSlip), matching: find.byType(Text)))) {
      final data = t.data ?? '';
      expect(RegExp('[٠-٩۰-۹]').hasMatch(data), isFalse, reason: data);
      // Every digit, KB and format name sits inside an isolate. "px" is part of the translated
      // pattern (each language writes its own unit, as FEAT-007's ready line did); until T16
      // translates checkPixels, ar falls back to the English "px".
      final outside = data.replaceAll(RegExp('[\u2066\u2068][^\u2069]*\u2069'), '');
      expect(RegExp(r'[0-9]|KB|JPEG|PNG').hasMatch(outside), isFalse, reason: data);
    }
  });

  for (final locale in AppLocalizations.supportedLocales.map((l) => l.toLanguageTag())) {
    testWidgets('$locale at 200% on 360x640: no overflow, no sideways scroll, Save, Share and Done reachable (AC-8.1)', (tester) async {
      await pump(tester, _State.matches, locale: _locale(locale), textScale: 2);
      expect(tester.takeException(), isNull);
      final l = lookupAppLocalizations(_locale(locale));
      for (final text in [l.exportSave, l.exportShare, l.exportDone]) {
        await tester.scrollUntilVisible(find.text(text), 80, scrollable: find.byType(Scrollable).first);
        expect(tester.getRect(find.text(text)).right, lessThanOrEqualTo(360));
      }
      for (final s in tester.widgetList<Scrollable>(find.byType(Scrollable))) {
        expect(s.axisDirection, anyOf(AxisDirection.down, AxisDirection.up), reason: 'no horizontal scroll');
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final s in [_State.mismatch, _State.unreadable]) {
    testWidgets('${s.name} at 200% in hi: no overflow', (tester) async {
      await pump(tester, s, locale: const Locale('hi'), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }

  // FEAT-006-T16: every locale shows its own check texts, never the English fallback.
  final en = lookupAppLocalizations(const Locale('en'));
  for (final locale in AppLocalizations.supportedLocales) {
    for (final s in [_State.matches, _State.mismatch]) {
      testWidgets('$locale ${s.name}: check texts render in that language (T16)', (tester) async {
        final l = lookupAppLocalizations(locale);
        await pump(tester, s, locale: locale);
        final texts = [
          s == _State.matches ? l.checkMatches : l.checkMismatch,
          l.checkLabelPixels, l.checkLabelFileSize, l.checkLabelFormat, l.checkTarget, l.checkThisFile,
          s == _State.matches ? l.checkMeets : l.checkDoesntMeet,
        ];
        final english = [
          s == _State.matches ? en.checkMatches : en.checkMismatch,
          en.checkLabelPixels, en.checkLabelFileSize, en.checkLabelFormat, en.checkTarget, en.checkThisFile,
          s == _State.matches ? en.checkMeets : en.checkDoesntMeet,
        ];
        for (var i = 0; i < texts.length; i++) {
          if (locale.languageCode != 'en' && texts[i] != 'Format') expect(texts[i], isNot(english[i]), reason: '$locale: ${english[i]}');
          expect(find.text(texts[i]), findsWidgets, reason: '$locale: ${texts[i]}');
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  group('goldens (G1 design, 360x640)', () {
    setUpAll(() => useTolerantGoldens(tolerance: 0.025)); // text anti-aliasing differs on Linux CI

    for (final locale in ['en', 'ar']) {
      for (final s in _State.values) {
        testWidgets('$locale ${s.name}', (tester) async {
          await pump(tester, s, locale: Locale(locale));
          await expectLater(find.byType(ResultScreen), matchesGoldenFile('goldens/check_${locale}_${s.name}.png'));
        });
      }
    }
    for (final locale in ['en', 'hi']) {
      testWidgets('$locale 200%', (tester) async {
        await pump(tester, _State.matches, locale: Locale(locale), textScale: 2);
        await expectLater(find.byType(ResultScreen), matchesGoldenFile('goldens/check_${locale}_font200.png'));
      });
    }
  });
}

Locale _locale(String tag) {
  final p = tag.split('-');
  return Locale(p[0], p.length > 1 ? p[1] : null);
}
