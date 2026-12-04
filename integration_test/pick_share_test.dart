import 'dart:io';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart' show OutputFormat;
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';

import 'package:exact_size/features/pick/domain/pick_types.dart';
import 'package:exact_size/features/pick/presentation/pick_controller.dart';
import 'package:exact_size/features/pick/presentation/pick_view.dart';
import 'package:exact_size/main.dart' as app;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../tool/metadata/check_output.dart';

/// FEAT-001-T25 (FR-20, AC-8.1, AC-8.2, AC-8.5), warm start: the real app and
/// bridge receive shares fired by `test_driver/share_intent_driver.dart` through
/// ShareTargetActivity. The driver also checks AC-8.3, a second warm share and a
/// cold start after this test. Synthetic image only.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('warm shares: file:// and no grant refused, content accepted, no stream refused', (tester) async {
    // App data survives reinstalls: drop a request left by an aborted run before the driver serves.
    final request = File('${(await getApplicationSupportDirectory()).path}/share_request');
    if (request.existsSync()) request.deleteSync();
    await app.main();
    // A slow CI emulator may not have built the first screen yet: wait for it (up to 30 s)
    // instead of looking once.
    for (var i = 0; i < 150 && find.byType(PickView).evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200)); // live binding: pump does not wait
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(PickView), findsOneWidget, reason: 'the pick screen did not appear within 30 s');
    final c = ProviderScope.containerOf(tester.element(find.byType(PickView)));

    Future<PickState> shareAndWait(String kind, bool Function(PickState) done) async {
      // Write then rename: the driver never sees a half-written request.
      await (await File('${request.path}.tmp').writeAsString(kind)).rename(request.path);
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200)); // live binding: pump does not wait
        await tester.pump();
        final s = c.read(pickControllerProvider);
        if (done(s)) return s;
      }
      fail('$kind share: no result within 20 s');
    }

    // AC-8.2: a file:// stream is refused before probing.
    var s = await shareAndWait('file', (s) => s.message != null);
    expect(s.message, PickMessage.itemNotOpenable);
    expect(find.text("We can't open that item. Choose a photo instead."), findsOneWidget);

    // AC-8.5: the stream without a read grant fails in the probe.
    s = await shareAndWait('nogrant', (s) => s.message == PickMessage.sourceUnavailable);
    expect(s.current, isNull);

    // AC-8.1: a granted MediaStore image goes on like a gallery pick (target step next).
    s = await shareAndWait('content', (s) => s.current != null);
    expect(s.current!.origin, PickOrigin.share);
    expect(s.current!.cameraFile, isNull, reason: 'shared images are never copied');
    expect(s.message, isNull);
    await tester.pumpAndSettle();
    // The target step's photo line (FEAT-005), size in bidi isolates.
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').replaceAll(RegExp('[\u2068\u2069]'), '').contains('120×80')),
        findsOneWidget);

    // A share without a stream: refused; the current image stays (AC-3.3).
    final current = s.current;
    s = await shareAndWait('nostream', (s) => s.message != null);
    expect(s.message, PickMessage.itemNotOpenable);
    expect(s.current, same(current));

    // FEAT-018-T07 (FR-6 share-in, AC-1.3): the seeded meta_camera.jpg shared from MediaStore is
    // accepted, then rendered and compressed to JPEG and PNG; neither output carries metadata.
    s = await shareAndWait('meta', (s) => s.current != null && !identical(s.current, current));
    expect(s.current!.origin, PickOrigin.share);
    const t = Target(120, 80);
    for (final format in OutputFormat.values) {
      final info = s.current!.info;
      final r = await const CropRenderer().render(RenderRequest(
          src: s.current!.handle, info: info, cropRect: CropMath.toCropRect(CropMath.initial(info, t), info, t),
          quarterTurns: 0, target: t));
      expect(r, isA<RenderOk>(), reason: 'share-in ${format.name} render');
      final plan = await const CompressionRunner().run(CompressionRequest(
          pixels: (r as RenderOk).pixels, maxKb: format == OutputFormat.png ? 200 : 60, format: format));
      expect(plan, isA<ReadyToWrite>(), reason: 'share-in ${format.name} compress');
      final bytes = (plan as ReadyToWrite).bytes;
      final problems = [...checkFile(bytes), ...canaryHits(bytes)];
      expect(problems.map(describe), isEmpty, reason: 'share-in ${format.name}');
      // ignore: avoid_print
      print('FEAT-018 share:meta_camera.jpg:${format.name} PASS');
    }
  });
}
