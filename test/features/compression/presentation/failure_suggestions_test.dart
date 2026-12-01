import 'package:exact_size/app.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:exact_size/features/compression/presentation/compression_providers.dart';
import 'package:exact_size/features/compression/presentation/failure_suggestions.dart';
import 'package:exact_size/ui/booth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// FEAT-015-T15: the failure screen body (FR-1, FR-2, FR-12, FR-14, FR-21,
/// NFR-4, AC-1.3, AC-1.4, AC-7.1, AC-8.1, AC-8.2, AC-8.5). Synthetic values.
void main() {
  final taps = <String>[];

  CompressionDone done(Reason reason,
          {int? closest = 61300,
          Direction dir = Direction.tooBig,
          bool probing = false,
          JpegProbe probe = JpegProbe.notRun,
          bool flattened = false}) =>
      CompressionDone(
          CompressionFailure(
              reason: reason, closestBytes: closest, direction: dir, probe: probe, probeFlattened: flattened),
          minKb: 20,
          maxKb: 50,
          probing: probing);

  SuggestionSet setFor(CompressionDone d, {OutputFormat format = OutputFormat.png, int switches = 0}) {
    final f = d.result as CompressionFailure;
    return suggest(SuggestionInput(
        reason: f.reason, runFormat: format, probe: f.probe, probeFlattened: f.probeFlattened, switches: switches));
  }

  Widget host(CompressionDone d, SuggestionSet s,
          {Locale locale = const Locale('en'), double textScale = 1, bool reduceMotion = false, bool switching = false}) =>
      ExactSizeApp(
        locale: locale,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale), disableAnimations: reduceMotion),
            child: Theme(
              data: Booth.theme(Theme.of(context)).copyWith(
                  textTheme: Theme.of(context).textTheme.apply(bodyColor: Booth.text, displayColor: Booth.text)),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: FailureSuggestions(
                    done: d,
                    suggestions: s,
                    switching: switching,
                    onSwitchJpeg: () => taps.add('jpeg'),
                    onTryFill: () => taps.add('fill'),
                    onEditTarget: () => taps.add('edit'),
                    onChooseAnother: () => taps.add('another'),
                    onBack: () => taps.add('back'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  setUp(taps.clear);

  /// Fill colour of the key labelled [label]: amber (primary) or chrome (tonal).
  Color? keyColor(WidgetTester tester, String label) => tester
      .widget<Material>(find.descendant(of: find.widgetWithText(FilledButton, label), matching: find.byType(Material)).first)
      .color;

  Future<void> fixedActionsWork(WidgetTester tester) async {
    for (final (label, tap) in [('Edit target', 'edit'), ('Choose another photo', 'another'), ('Back', 'back')]) {
      await tester.tap(find.text(label));
      expect(taps.last, tap, reason: label);
    }
  }

  for (final reason in suggestionReasons) {
    testWidgets('${reason.code}: message first, then the fixed actions, all enabled; no success state (AC-1.3)', (tester) async {
      final d = done(reason, dir: reason == Reason.belowMin || reason == Reason.pngBelowMin ? Direction.tooSmall : Direction.tooBig);
      await tester.pumpWidget(host(d, setFor(d)));
      final message = find.byType(BoothNotice).first;
      expect(tester.getTopLeft(message).dy, lessThan(tester.getTopLeft(find.text('Edit target')).dy));
      expect(find.textContaining('Matches'), findsNothing);
      expect(find.text('Save'), findsNothing);
      await fixedActionsWork(tester);
    });
  }

  testWidgets('probing: Checking options, no items, fixed actions enabled; the message stays put (AC-1.4, AC-7.1)', (tester) async {
    final early = done(Reason.pngAboveMax, probing: true);
    await tester.pumpWidget(host(early, setFor(early)));
    expect(find.text('Checking options'), findsOneWidget);
    expect(find.text('Make a JPEG instead'), findsNothing);
    final before = tester.getTopLeft(find.byType(BoothNotice).first);
    await fixedActionsWork(tester);

    final last = done(Reason.pngAboveMax, probe: JpegProbe.fits);
    await tester.pumpWidget(host(last, setFor(last)));
    expect(find.text('Checking options'), findsNothing);
    expect(find.text('Make a JPEG instead'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(BoothNotice).first), before);
    await tester.tap(find.text('Make a JPEG instead'));
    expect(taps.last, 'jpeg');
  });

  testWidgets('one polite announcement when the items arrive, focus not moved (FR-21)', (tester) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (m) async {
      final data = (m as Map)['data'] as Map;
      if (m['type'] == 'announce') said.add(data['message'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null));
    final early = done(Reason.pngAboveMax, probing: true);
    await tester.pumpWidget(host(early, setFor(early)));
    final last = done(Reason.pngAboveMax, probe: JpegProbe.fits);
    await tester.pumpWidget(host(last, setFor(last)));
    await tester.pumpWidget(host(last, setFor(last))); // a rebuild does not announce again
    expect(said.map((s) => s.replaceAll(RegExp('[\u2068\u2069]'), '')), ['Things to try: 2.']);
  });

  testWidgets('accessible names include the caveats; the switch key is amber, Edit target chrome (AC-8.2, G3)', (tester) async {
    final handle = tester.ensureSemantics();
    final d = done(Reason.pngAboveMax, probe: JpegProbe.fitsLowQuality, flattened: true);
    await tester.pumpWidget(host(d, setFor(d)));
    expect(
        find.bySemanticsLabel(RegExp(
            r'Make a JPEG instead\s+Only if your form accepts JPEG\.\s+Transparent areas become white\.\s+The JPEG will be at lower quality\.')),
        findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Edit target\s+A smaller picture size makes a smaller file')), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Make a JPEG instead'), findsOneWidget);
    expect(keyColor(tester, 'Make a JPEG instead'), Booth.flash);
    expect(keyColor(tester, 'Edit target'), Booth.key);
    handle.dispose();
  });

  testWidgets('no switch item: Edit target is the amber key; the tip is text, not a button', (tester) async {
    final d = done(Reason.tooDegraded);
    await tester.pumpWidget(host(d, setFor(d, format: OutputFormat.jpeg)));
    expect(find.textContaining('so we didn\'t make it'), findsOneWidget);
    expect(find.text('A photo with a plain background and even light makes a smaller file.'), findsOneWidget);
    expect(find.ancestor(of: find.textContaining('plain background'), matching: find.byType(ButtonStyleButton)), findsNothing);
    expect(keyColor(tester, 'Edit target'), Booth.flash);
  });

  testWidgets('probe skipped or timed out: no items; message and fixed actions stay', (tester) async {
    final d = done(Reason.pngBelowMin, dir: Direction.tooSmall, probe: JpegProbe.skipped);
    await tester.pumpWidget(host(d, setFor(d)));
    expect(find.text('Make a JPEG instead'), findsNothing);
    expect(find.byType(BoothNotice), findsOneWidget);
    expect(find.textContaining('larger picture size'), findsOneWidget);
    await fixedActionsWork(tester);
  });

  testWidgets('chain used up: the none-left notice; switching disables switch keys (FR-15, FR-24)', (tester) async {
    final d = done(Reason.belowMin, dir: Direction.tooSmall);
    await tester.pumpWidget(host(d, setFor(d, format: OutputFormat.jpeg, switches: 1)));
    expect(find.text("We've tried the options we can. Check the limits on your form."), findsOneWidget);

    final fits = done(Reason.pngAboveMax, probe: JpegProbe.fits);
    await tester.pumpWidget(host(fits, setFor(fits), switching: true));
    await tester.tap(find.text('Make a JPEG instead'));
    expect(taps, isEmpty);
  });

  testWidgets('reduced motion shows a still "Checking options"', (tester) async {
    final d = done(Reason.pngAboveMax, probing: true);
    await tester.pumpWidget(host(d, setFor(d), reduceMotion: true));
    expect(find.byIcon(Icons.hourglass_empty), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('tap targets and text contrast meet the guidelines (NFR-4)', (tester) async {
    final handle = tester.ensureSemantics();
    final d = done(Reason.pngAboveMax, probe: JpegProbe.fits);
    await tester.pumpWidget(host(d, setFor(d)));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  for (final locale in ['en', 'ar', 'hi']) {
    testWidgets('360×640 at 200% in $locale: nothing overflows; RTL mirrors (AC-8.5)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final d = done(Reason.pngAboveMax, probe: JpegProbe.fitsLowQuality, flattened: true);
      await tester.pumpWidget(host(d, setFor(d), locale: Locale(locale), textScale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final dir = Directionality.of(tester.element(find.byType(FailureSuggestions)));
      expect(dir, locale == 'ar' ? TextDirection.rtl : TextDirection.ltr);
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
