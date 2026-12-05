import 'dart:ui' show Tristate;

import 'package:exact_size/app.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:exact_size/features/target/presentation/target_form_controller.dart';
import 'package:exact_size/features/target/presentation/target_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _info = SourceInfo(
    rawWidth: 4000, rawHeight: 3000, mime: 'image/jpeg', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);

/// FEAT-010-T05: the DPI field under "More options" (FR-1, FR-2, FR-7, FR-9, NFR-2; tasks.md Design notes).
void main() {
  late List<TargetSpec> specs;
  late ProviderContainer c;
  setUp(() => specs = []);

  final dpi = find.widgetWithText(TextField, 'DPI (optional)');
  final toggle = find.text('More options');
  final expand = find.byIcon(Icons.expand_more);
  const helper = 'A label stored in the file. It does not change the pixels.';

  Future<void> pump(WidgetTester tester,
      {double scale = 1, Size size = const Size(1080, 2400), double ratio = 3, TargetInput? input}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    c = ProviderContainer();
    addTearDown(c.dispose);
    if (input != null) c.read(targetFormProvider.notifier).fill(input);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: ExactSizeApp(
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: TargetScreen(
              info: _info,
              onContinue: (spec) {
                specs.add(spec);
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('crop'))));
              },
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(find.widgetWithText(TextField, 'Width'), '300');
    await tester.enterText(find.widgetWithText(TextField, 'Height'), '400');
    await tester.enterText(find.widgetWithText(TextField, 'Maximum size'), '50');
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> tapContinue(WidgetTester tester) => tap(tester, find.widgetWithText(FilledButton, 'Continue'));

  testWidgets('fresh step: folded, Continue works with no DPI (FR-1, FR-3)', (tester) async {
    await pump(tester);
    expect(toggle, findsOneWidget);
    expect(dpi, findsNothing);
    await fill(tester);
    await tapContinue(tester);
    expect(specs.single.dpi, isNull);
  });

  testWidgets('open, type 300, continue: the spec carries it; the row cannot fold a value (FR-1, FR-9)', (tester) async {
    await pump(tester);
    await fill(tester);
    await tap(tester, toggle);
    expect(dpi, findsOneWidget);
    expect(find.text(helper), findsOneWidget);
    expect(expand, findsOneWidget);
    await tester.enterText(dpi, '300');
    await tester.pumpAndSettle();
    expect(expand, findsNothing, reason: 'a held value turns the toggle into a header');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(dpi, findsOneWidget);
    await tester.enterText(dpi, '');
    await tester.pumpAndSettle();
    expect(dpi, findsOneWidget, reason: 'clearing never folds the field under the cursor');
    expect(expand, findsOneWidget);
    await tester.enterText(dpi, '300');
    await tapContinue(tester);
    expect(specs.single.dpi, 300);
  });

  testWidgets('folding again hides the empty field', (tester) async {
    await pump(tester);
    await tap(tester, toggle);
    await tap(tester, toggle);
    expect(dpi, findsNothing);
  });

  for (final (typed, message) in [
    ('1201', 'Enter a DPI between \u{2068}1\u{2069} and \u{2068}1,200\u{2069}.'),
    ('300.5', 'Use a whole number for DPI.'),
  ]) {
    testWidgets('"$typed" blocks Continue with its message, field focused (FR-2)', (tester) async {
      await pump(tester);
      await fill(tester);
      await tap(tester, toggle);
      await tester.enterText(dpi, typed);
      await tapContinue(tester);
      expect(specs, isEmpty);
      expect(find.text(message), findsOneWidget);
      expect(tester.widget<TextField>(dpi).focusNode!.hasFocus, isTrue);
      expect(expand, findsNothing);
    });
  }

  testWidgets('a value already in the form (preset or Back) opens the section with it (FR-7)', (tester) async {
    await pump(tester, input: const TargetInput(width: '200', height: '230', maxKb: '50', dpi: '200'));
    expect(tester.widget<TextField>(dpi).controller!.text, '200');
  });

  testWidgets('accessibility at 200% on 360x640: labels, expanded state, 48 dp targets, no overflow (NFR-2)',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, scale: 2, size: const Size(360, 640), ratio: 1);
    final row = find.ancestor(of: toggle, matching: find.byType(InkWell));
    SemanticsData data() => tester.getSemantics(row).getSemanticsData();
    expect(data().label, 'More options');
    expect(data().flagsCollection.isButton, isTrue);
    expect(data().flagsCollection.isExpanded, Tristate.isFalse);
    await tap(tester, toggle);
    expect(data().flagsCollection.isExpanded, Tristate.isTrue);
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.enterText(dpi, '0');
    await tapContinue(tester);
    expect(tester.takeException(), isNull);
    final node = tester.getSemantics(dpi);
    expect(node.label, contains('DPI (optional)'));
    expect(node.hint, contains('Enter a DPI between'));
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
