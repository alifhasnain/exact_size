import 'package:exact_size/app.dart';
import 'package:exact_size/features/pick/presentation/pick_controller.dart';
import 'package:exact_size/features/pick/presentation/pick_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// FEAT-025-T17 (AC-2.1, FR-16, design.md section 1, layout L-B): a banner arriving in the slot
/// never moves a key, the plaque or the privacy entry.
void main() {
  Future<Map<String, Rect>> rects(WidgetTester tester, Size size, double scale, double adHeight) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ExactSizeApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: PickView(
              state: const PickState(cameraAvailable: true),
              onLaunch: (_) {},
              onCancel: () {},
              onPrivacy: () {},
              adSlot: SizedBox(key: const ValueKey('ad'), height: adHeight),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.pixels, 0);
    return {
      for (final label in [
        'ExactSize',
        'Take a photo',
        'Choose from gallery',
        'Choose from files',
        'How your photos are handled',
        'Your photos are resized on your phone. ExactSize never uploads them.',
      ])
        if (find.text(label).evaluate().isNotEmpty) label: tester.getRect(find.text(label).first),
    };
  }

  for (final size in const [Size(360, 640), Size(411, 891)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('nothing moves when the ad loads: $size, text ${scale}x', (tester) async {
        final before = await rects(tester, size, scale, 0);
        final after = await rects(tester, size, scale, 16 + 1 + 8 + 60);
        expect(before.keys, containsAll(['Take a photo', 'Choose from gallery', 'How your photos are handled']));
        expect(after, before);
      });
    }
  }
}
