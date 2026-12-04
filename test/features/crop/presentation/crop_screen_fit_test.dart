import 'dart:io';

import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/presentation/crop_controller.dart';
import 'package:exact_size/features/crop/presentation/crop_screen.dart';
import 'package:exact_size/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'crop_screen_test.dart' show pumpScreen, source;

/// FEAT-008-T16 (FR-1, FR-5, FR-13, FR-17 to FR-19, FR-30, FR-31, NFR-4; design.md).
void main() {
  final l = lookupAppLocalizations(const Locale('en'));
  final portrait = source(3000, 4000); // borders at the sides on 400x300
  const landscape = Target(400, 300);

  Future<void> tapMode(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('FR-1: exactly two options; the photo is never stretched', (tester) async {
    await pumpScreen(tester, portrait, landscape);
    final seg = tester.widget<SegmentedButton<FitMode>>(find.byType(SegmentedButton<FitMode>));
    expect(seg.segments.map((s) => s.value), [FitMode.fill, FitMode.fit]);
    expect(find.text(l.fitModeFill), findsOneWidget);
    expect(find.text(l.fitModeFit), findsOneWidget);
    for (final f in Directory('lib/features/crop').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      expect(RegExp(r'BoxFit\.fill|diagonal3Values|scaleByDouble').hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  testWidgets('Fill shows its hint and every tool; Fit shows its hint, the notice, the rule line and rotate only',
      (tester) async {
    await pumpScreen(tester, portrait, landscape);
    expect(find.text(l.fitModeFillHint), findsOneWidget);
    expect(find.text(l.fitFormRuleNote), findsNothing);
    expect(find.textContaining('White borders'), findsNothing);
    for (final t in [l.cropButtonCentre, l.cropButtonReset]) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.byTooltip(l.cropButtonZoomIn), findsOneWidget);

    await tapMode(tester, l.fitModeFit);
    expect(find.text(l.fitModeFitHint), findsOneWidget);
    expect(find.textContaining('White borders will be added at the sides.'), findsOneWidget);
    expect(find.text(l.fitFormRuleNote), findsOneWidget);
    for (final t in [l.cropButtonCentre, l.cropButtonReset]) {
      expect(find.text(t), findsNothing);
    }
    for (final t in [l.cropButtonZoomIn, l.cropButtonZoomOut, l.cropButtonMoveLeft, l.cropButtonMoveUp]) {
      expect(find.byTooltip(t), findsNothing, reason: t);
    }
    expect(find.byTooltip(l.cropButtonRotateClockwise), findsOneWidget);
    expect(find.byTooltip(l.cropButtonRotateCounterclockwise), findsOneWidget);

    await tapMode(tester, l.fitModeFill);
    expect(find.text(l.fitFormRuleNote), findsNothing);
    expect(find.text(l.cropButtonReset), findsOneWidget);
  });

  testWidgets('FR-13: same shape shows the note, no borders notice and no rule line', (tester) async {
    await pumpScreen(tester, source(4000, 3000), landscape);
    await tapMode(tester, l.fitModeFit);
    expect(find.text(l.fitSameShape), findsOneWidget);
    expect(find.text(l.fitFormRuleNote), findsNothing);
    expect(find.textContaining('White borders'), findsNothing);
  });

  testWidgets('AC-2.5, FR-5: toggling never changes the target or the source', (tester) async {
    final c = await pumpScreen(tester, portrait, landscape);
    for (var i = 0; i < 4; i++) {
      await tapMode(tester, i.isEven ? l.fitModeFit : l.fitModeFill);
      final s = c.read(cropControllerProvider)!;
      expect(s.target, landscape);
      expect(identical(s.info, portrait), isTrue);
    }
    final screen = tester.widget<CropScreen>(find.byType(CropScreen));
    expect(screen.target, landscape);
  });

  testWidgets('FR-30: one polite announcement per mode change', (tester) async {
    final spoken = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (m) async {
      final data = (m as Map)['data'] as Map?;
      if (data?['message'] is String) spoken.add(data!['message'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null));
    await pumpScreen(tester, portrait, landscape);
    await tapMode(tester, l.fitModeFit);
    expect(spoken.where((s) => s == l.fitModeSelectedFit), hasLength(1));
    expect(spoken.where((s) => s.contains('White borders')), hasLength(1));
    await tapMode(tester, l.fitModeFit); // already selected: nothing new
    expect(spoken.where((s) => s == l.fitModeSelectedFit), hasLength(1));
    await tapMode(tester, l.fitModeFill);
    expect(spoken.where((s) => s == l.fitModeSelectedFill), hasLength(1));
  });

  testWidgets('NFR-4: tap targets and text contrast in Fit', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, portrait, landscape);
    await tapMode(tester, l.fitModeFit);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    final group = tester.getSemantics(find.bySemanticsLabel(l.fitModeGroupLabel));
    expect(group, isNotNull);
    handle.dispose();
  });

  for (final lang in ['en', 'ar', 'hi']) {
    testWidgets('$lang at 360x640 and 200%: nothing clips; the control follows the text direction', (tester) async {
      final ll = lookupAppLocalizations(Locale(lang));
      await pumpScreen(tester, portrait, landscape, locale: Locale(lang), textScale: 2);
      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpAndSettle();
      await tester.tap(find.text(ll.fitModeFit));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final fill = tester.getCenter(find.text(ll.fitModeFill)), fit = tester.getCenter(find.text(ll.fitModeFit));
      expect(lang == 'ar' ? fill.dx > fit.dx : fill.dx < fit.dx, isTrue, reason: 'Fill comes first in reading order');
      await tester.scrollUntilVisible(find.text(ll.fitFormRuleNote), 100, scrollable: find.byType(Scrollable).last);
      expect(find.text(ll.fitFormRuleNote), findsOneWidget);
    });
  }

  group('FEAT-008-T18 (FR-20, AC-5.2): preset background line', () {
    testWidgets('with the rule: the stronger line replaces the generic one in Fit with borders', (tester) async {
      await pumpScreen(tester, portrait, landscape, backgroundRule: true);
      expect(find.text(l.fitPresetBackgroundNote), findsNothing, reason: 'Fill');
      await tapMode(tester, l.fitModeFit);
      expect(find.text(l.fitPresetBackgroundNote), findsOneWidget);
      expect(find.text(l.fitFormRuleNote), findsNothing);
      await tapMode(tester, l.fitModeFill);
      expect(find.text(l.fitPresetBackgroundNote), findsNothing);
      expect(find.text(l.fitFormRuleNote), findsNothing);
    });

    testWidgets('without the rule: the generic line only', (tester) async {
      await pumpScreen(tester, portrait, landscape);
      await tapMode(tester, l.fitModeFit);
      expect(find.text(l.fitFormRuleNote), findsOneWidget);
      expect(find.text(l.fitPresetBackgroundNote), findsNothing);
    });

    testWidgets('with the rule but no borders: neither line', (tester) async {
      await pumpScreen(tester, source(4000, 3000), landscape, backgroundRule: true);
      await tapMode(tester, l.fitModeFit);
      expect(find.text(l.fitPresetBackgroundNote), findsNothing);
      expect(find.text(l.fitFormRuleNote), findsNothing);
    });
  });
}
