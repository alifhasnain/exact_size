import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:exact_size/app.dart';
import 'package:exact_size/app_flow.dart';
import 'package:exact_size/di/injection.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart' hide Reason;
import 'package:exact_size/features/compression/domain/compression_result.dart' as out show Reason;
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/compression/presentation/compression_providers.dart';
import 'package:exact_size/features/compression/presentation/failure_suggestions.dart';
import 'package:exact_size/features/compression/presentation/suggestion_controller.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/data/preview_decoder.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/data/source_probe.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/pick/data/pick_outcome_log.dart';
import 'package:exact_size/features/pick/data/system_picker.dart';
import 'package:exact_size/features/pick/domain/pick_types.dart';
import 'package:exact_size/features/crop/presentation/crop_controller.dart';
import 'package:exact_size/features/crop/presentation/crop_screen.dart';
import 'package:exact_size/features/export/presentation/export_panel.dart';
import 'package:exact_size/features/export/presentation/result_screen.dart';
import 'package:exact_size/features/pick/presentation/pick_controller.dart';
import 'package:exact_size/features/pick/presentation/pick_screen.dart';
import 'package:exact_size/features/presets/presentation/preset_providers.dart';
import 'package:exact_size/features/preview/domain/measured_output.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:exact_size/features/target/presentation/target_form_controller.dart';
import 'package:exact_size/features/target/presentation/target_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test_support/fake_check_overrides.dart';
import '../test_support/fake_output_measurer.dart';
import '../test_support/fake_system_picker.dart';
import '../test_support/test_pixels.dart';

const _info = SourceInfo(
    rawWidth: 40, rawHeight: 30, mime: 'image/jpeg', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);
const _uri = 'content://media/external/images/media/[PLACEHOLDER]';
const _camUri = 'content://com.trinomiallabs.exactsize.camera/camera/[PLACEHOLDER]';

class _Probe extends SourceProbe {
  @override
  Future<ProbeResult> probe(SourceHandle src) async => const ProbeOk(_info);
}

/// Hands out pre-made previews, or waits on [gate], or answers [error].
/// Records starts and cancels instead of compressing (T11).
class _FakeCompression extends CompressionController {
  final requests = <CompressionRequest>[];
  var cancels = 0;
  @override
  Future<void> start(CompressionRequest request) async {
    requests.add(request);
    state = CompressionRunning(pass: 0, maxPasses: 8, minKb: request.minKb, maxKb: request.maxKb);
  }

  @override
  Future<void> cancel() async => cancels++;
}

/// Finishes every run with [result] at once (FEAT-006-T12).
class _DoneCompression extends _FakeCompression {
  _DoneCompression(this.result);
  final CompressionSuccess result;
  @override
  Future<void> start(CompressionRequest request) async {
    requests.add(request);
    state = CompressionDone(result, maxKb: request.maxKb);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    File(result.tempFilePath).deleteSync();
    state = const CompressionIdle();
  }
}

/// Answers the n-th start with the n-th scripted state (FEAT-015-T16).
class _ScriptedCompression extends _FakeCompression {
  _ScriptedCompression(this.script);
  final List<CompressionRunState Function(CompressionRequest)> script;
  @override
  Future<void> start(CompressionRequest request) async {
    requests.add(request);
    state = script[requests.length - 1](request);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    if (state case CompressionDone(result: CompressionSuccess(:final tempFilePath))) File(tempFilePath).deleteSync();
    state = const CompressionIdle();
  }
}

class _Decoder implements PreviewDecoder {
  final previews = <ui.Image>[];
  final handed = <ui.Image>[];
  Completer<PreviewResult>? gate;
  Reason? error;
  @override
  bool get debugForceOutOfMemory => false;
  @override
  Future<PreviewResult> decode(SourceHandle src, SourceInfo info, {int maxSide = 2048}) async {
    if (gate != null) return gate!.future;
    if (error != null) return PreviewErr(error!);
    final image = previews.removeAt(0);
    handed.add(image);
    return PreviewOk(image, 1);
  }
}

/// FEAT-005-T01 (R2, OQ-T5): the target route releases the image on pop only
/// when that image is still current. A newer pick or share closes the route
/// with popUntil and must keep the new image and its camera file.
void main() {
  late FakeSystemPicker picker;
  late Directory tmp;
  late TempFiles files;
  late _Decoder decoder;

  setUp(() async {
    await getIt.reset();
    picker = FakeSystemPicker();
    tmp = Directory.systemTemp.createTempSync('app_flow');
    files = TempFiles(tmp, folder: 'camera');
    await files.dir.create();
    getIt
      ..registerSingleton<SystemPicker>(picker)
      ..registerSingleton<TempFiles>(files, instanceName: 'camera')
      ..registerSingleton<SourceProbe>(_Probe())
      ..registerSingleton(PickOutcomeLog((_) {}));
    decoder = _Decoder();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  String cam() {
    final r = Random.secure();
    final name = '${List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.jpg';
    File('${files.dir.path}/$name').writeAsBytesSync(List.filled(10, 1));
    return name;
  }

  bool exists(String name) => File('${files.dir.path}/$name').existsSync();

  /// Lets the controller's real file I/O finish (it runs outside the fake clock).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
  }

  Future<void> deliver(WidgetTester tester, SystemPickResult r) async {
    picker.deliver(r);
    await settle(tester);
  }

  Future<ProviderContainer> pumpApp(WidgetTester tester, {List<Override> overrides = const []}) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [previewDecoderProvider.overrideWithValue(decoder), ...overrides],
      child: const ExactSizeApp(locale: Locale('en')),
    ));
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byType(PickScreen)));
  }

  int targetRoutes(WidgetTester tester) => find.byType(TargetScreen, skipOffstage: false).evaluate().length;

  testWidgets('(a) a new pick or share mid-flow keeps the new image and its camera file', (tester) async {
    final c = await pumpApp(tester);
    PickState st() => c.read(pickControllerProvider);

    final a = cam();
    await deliver(tester, Captured(uri: _camUri, fileName: a));
    final imageA = st().current;
    expect(imageA?.cameraFile, a);
    expect(targetRoutes(tester), 1);

    final b = cam();
    await deliver(tester, Captured(uri: _camUri, fileName: b));
    expect(st().current, isNotNull, reason: 'the popUntil pop must not release B');
    expect(st().current, isNot(same(imageA)));
    expect(st().current!.cameraFile, b);
    expect(exists(b), isTrue);
    expect(exists(a), isFalse, reason: 'PickController deletes the previous camera file');
    expect(targetRoutes(tester), 1);

    await deliver(tester, const Picked(uri: _uri, origin: PickOrigin.share));
    expect(st().current?.origin, PickOrigin.share);
    expect(exists(b), isFalse);
    expect(targetRoutes(tester), 1);
  });

  testWidgets('(b) Back on the target step releases the image and empties the camera folder', (tester) async {
    final c = await pumpApp(tester);
    final a = cam();
    await deliver(tester, Captured(uri: _camUri, fileName: a));
    expect(c.read(pickControllerProvider).current, isNotNull);

    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await settle(tester);

    expect(c.read(pickControllerProvider).current, isNull);
    expect(files.dir.listSync(), isEmpty);
    expect(targetRoutes(tester), 0);
    expect(find.byType(PickScreen), findsOneWidget);
  });

  group('crop step (T10)', () {
    const spec = TargetSpec(width: 30, height: 30, maxKb: 50, format: OutputFormat.jpeg);

    Future<ui.Image> image(WidgetTester tester) async => (await tester.runAsync(() {
          final r = ui.PictureRecorder();
          Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 40, 30), Paint()..color = const Color(0xFF8899AA));
          return r.endRecording().toImage(40, 30);
        }))!;

    /// App with one gallery image on the target step; returns the container.
    Future<ProviderContainer> onTargetStep(WidgetTester tester, {List<Override> overrides = const []}) async {
      final c = await pumpApp(tester, overrides: overrides);
      await deliver(tester, const Picked(uri: _uri, origin: PickOrigin.gallery));
      return c;
    }

    void openCrop(WidgetTester tester, ProviderContainer c, TargetSpec s) => openCropStep(
        tester.element(find.byType(TargetScreen)), c.read(pickControllerProvider).current!, s);

    testWidgets('progress at 500 ms, not 499; a decode error shows the reason; Choose another releases once',
        (tester) async {
      decoder.gate = Completer();
      final c = await onTargetStep(tester);
      final picked = c.read(pickControllerProvider).current;
      openCrop(tester, c, spec);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 499));
      expect(find.text('Opening your photo…'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Opening your photo…'), findsOneWidget);

      decoder.gate!.complete(const PreviewErr(Reason.corruptInput));
      await tester.pumpAndSettle();
      expect(find.text('Opening your photo…'), findsNothing);
      expect(find.text("We can't read this file. Choose another photo."), findsOneWidget);

      final states = <PickState>[];
      c.listen(pickControllerProvider, (_, next) => states.add(next));
      await tester.tap(find.text('Choose another photo'));
      await settle(tester);
      expect(states.where((s) => s.current == null), hasLength(1), reason: 'one release, none from the T01 guard');
      expect(c.read(pickControllerProvider).current, isNull);
      expect(picked, isNotNull);
      expect(c.read(cropControllerProvider), isNull);
      expect(find.byType(PickScreen), findsOneWidget);
      expect(targetRoutes(tester), 0);
    });

    testWidgets('the preview is disposed when the crop route goes', (tester) async {
      decoder.previews.add(await image(tester));
      final c = await onTargetStep(tester);
      openCrop(tester, c, spec);
      await tester.pumpAndSettle();
      expect(find.byType(CropScreen), findsOneWidget);
      expect(decoder.handed.single.debugDisposed, isFalse);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(decoder.handed.single.debugDisposed, isTrue);
      expect(c.read(pickControllerProvider).current, isNotNull, reason: 'Back from crop keeps the photo');
    });

    testWidgets('re-entry with the same spec keeps the crop; a changed spec starts it again', (tester) async {
      for (var i = 0; i < 3; i++) {
        decoder.previews.add(await image(tester));
      }
      final c = await onTargetStep(tester);
      final nav = tester.state<NavigatorState>(find.byType(Navigator));

      openCrop(tester, c, spec);
      await tester.pumpAndSettle();
      final initial = c.read(cropControllerProvider)!.crop;
      c.read(cropControllerProvider.notifier).drag(-6, 0);
      final moved = c.read(cropControllerProvider)!.crop;
      expect(moved, isNot(initial));
      nav.pop();
      await tester.pumpAndSettle();

      openCrop(tester, c, spec);
      await tester.pumpAndSettle();
      expect(c.read(cropControllerProvider)!.crop, moved);
      nav.pop();
      await tester.pumpAndSettle();

      openCrop(tester, c, const TargetSpec(width: 40, height: 20, maxKb: 50, format: OutputFormat.jpeg));
      await tester.pumpAndSettle();
      expect(c.read(cropControllerProvider)!.target.height, 20);
      expect(c.read(cropControllerProvider)!.crop, isNot(moved));
    });

    for (final rule in [true, false]) {
      testWidgets('FEAT-008-T18: the target step hands the preset background rule ($rule) to the crop step', (tester) async {
        decoder.previews.add(await image(tester));
        final c = await onTargetStep(tester, overrides: [presetBackgroundRuleProvider.overrideWithValue(rule)]);
        expect(c.read(presetBackgroundRuleProvider), rule);
        for (final (label, v) in [('Width', '40'), ('Height', '30'), ('Maximum size', '50')]) {
          await tester.enterText(find.widgetWithText(TextField, label), v);
        }
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
        await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
        await tester.pumpAndSettle();
        expect(tester.widget<CropScreen>(find.byType(CropScreen)).backgroundRule, rule);
      });
    }

    testWidgets('Continue hands the same buffer to compression once with the spec; leaving the running result screen cancels (T11, FEAT-007-T19)',
        (tester) async {
      decoder.previews.add(await image(tester));
      final compression = _FakeCompression();
      final rendered = <PixelBuffer>[];
      final c = await onTargetStep(tester, overrides: [
        compressionControllerProvider.overrideWith(() => compression),
        cropRenderProvider.overrideWithValue((req, cancel) async {
          final p = TestPixels(req.target.width, req.target.height, 3, Uint8List(req.target.width * req.target.height * 3),
              hasTransparency: false);
          rendered.add(p);
          return RenderOk(p);
        }),
      ]);
      const withMin = TargetSpec(width: 30, height: 30, minKb: 20, maxKb: 50, format: OutputFormat.png);
      openCrop(tester, c, withMin);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500)); // route transition; the result spinner never settles

      expect(compression.requests, hasLength(1));
      final r = compression.requests.single;
      expect(r.pixels, same(rendered.single), reason: 'the buffer moves, not copied (ADR-003)');
      expect((r.minKb, r.maxKb, r.format), (20, 50, OutputFormat.png));
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.byType(ExportPanel), findsNothing, reason: 'no Save or Share while running (FR-1)');

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(compression.cancels, 1);
      expect(compression.requests, hasLength(1));
      expect(find.byType(CropScreen), findsOneWidget, reason: 'back on crop');
    });

    testWidgets('FEAT-006-T12: a mismatch deletes nothing more, and Back lands on the crop step with photo and spec kept (AC-3.3)',
        (tester) async {
      decoder.previews.add(await image(tester));
      final out = File('${tmp.path}/[PLACEHOLDER].jpg')..writeAsBytesSync(List.filled(48200, 1));
      final compression = _DoneCompression(CompressionSuccess(tempFilePath: out.path, sizeBytes: 48200, format: OutputFormat.jpeg));
      final c = await onTargetStep(tester, overrides: [
        ...fakeCheckOverrides(
          result: const Measured(MeasuredOutput(bytes: 48200, width: 31, height: 30, format: OutputFormat.jpeg, hasAlpha: false)),
          decoder: FakePreviewDecoder(const PreviewErr(Reason.internalError)),
        ),
        compressionControllerProvider.overrideWith(() => compression),
        cropRenderProvider.overrideWithValue((req, cancel) async => RenderOk(TestPixels(
            req.target.width, req.target.height, 3, Uint8List(req.target.width * req.target.height * 3),
            hasTransparency: false))),
      ]);
      const spec = TargetSpec(width: 30, height: 30, maxKb: 50, format: OutputFormat.jpeg);
      openCrop(tester, c, spec);
      await tester.pumpAndSettle();
      final before = c.read(cropControllerProvider)!;
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(find.textContaining("doesn't match your target"), findsOneWidget);
      expect(find.byType(ExportPanel), findsNothing);
      expect(compression.cancels, 1, reason: 'the single deleter ran once (FR-10)');

      await tester.tap(find.widgetWithText(FilledButton, 'Back'));
      await tester.pumpAndSettle();
      expect(find.byType(CropScreen), findsOneWidget);
      expect(find.byType(ResultScreen), findsNothing);
      final after = c.read(cropControllerProvider)!;
      expect(after.target, before.target, reason: 'spec kept');
      expect(after.crop, before.crop, reason: 'crop kept');
      expect(c.read(pickControllerProvider).current, isNotNull, reason: 'photo kept');
      expect(compression.requests, hasLength(1));
    });

    for (final entered in const [
      TargetSpec(width: 30, height: 30, minKb: 20, maxKb: 50, format: OutputFormat.png),
      TargetSpec(width: 30, height: 30, maxKb: 70, format: OutputFormat.jpeg),
    ]) {
      testWidgets('FEAT-006-T05: the result screen gets the spec as entered (min ${entered.minKb})', (tester) async {
        decoder.previews.add(await image(tester));
        final c = await onTargetStep(tester, overrides: [
          compressionControllerProvider.overrideWith(_FakeCompression.new),
          cropRenderProvider.overrideWithValue((req, cancel) async => RenderOk(TestPixels(
              req.target.width, req.target.height, 3, Uint8List(req.target.width * req.target.height * 3),
              hasTransparency: false))),
        ]);
        openCrop(tester, c, entered);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final spec = tester.widget<ResultScreen>(find.byType(ResultScreen)).spec;
        expect((spec.width, spec.height, spec.minKb, spec.maxKb, spec.format),
            (entered.width, entered.height, entered.minKb, entered.maxKb, entered.format));
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
      });
    }
  });

  group('FEAT-015-T16 switch and edit flow', () {
    const png = TargetSpec(width: 30, height: 30, minKb: 20, maxKb: 50, format: OutputFormat.png);
    const typed = TargetInput(width: '30', height: '30', minKb: '20', maxKb: '50', format: OutputFormat.png);

    Future<ui.Image> image(WidgetTester tester) async => (await tester.runAsync(() {
          final r = ui.PictureRecorder();
          Canvas(r).drawRect(const Rect.fromLTWH(0, 0, 40, 30), Paint()..color = const Color(0xFF8899AA));
          return r.endRecording().toImage(40, 30);
        }))!;

    CompressionRunState fail(CompressionRequest r, out.Reason reason,
            {Direction dir = Direction.tooBig, JpegProbe probe = JpegProbe.fits, Set<Notice> notices = const {}}) =>
        CompressionDone(
            CompressionFailure(reason: reason, closestBytes: 61300, direction: dir, probe: probe, notices: notices),
            minKb: r.minKb,
            maxKb: r.maxKb,
            formatSwitched: r.formatSwitched);

    CompressionRunState Function(CompressionRequest) succeed(Set<Notice> notices) => (r) {
          final out = File('${tmp.path}/[PLACEHOLDER].jpg')..writeAsBytesSync(List.filled(48200, 1));
          return CompressionDone(
              CompressionSuccess(tempFilePath: out.path, sizeBytes: 48200, format: r.format, notices: notices),
              minKb: r.minKb,
              maxKb: r.maxKb,
              formatSwitched: r.formatSwitched);
        };

    /// Crop step for [png] with typed target values, then Continue; the render records each buffer.
    Future<(ProviderContainer, List<PixelBuffer>)> onFailure(WidgetTester tester, _ScriptedCompression compression,
        {bool fit = false, List<RenderRequest>? renders, void Function(ProviderContainer)? beforeFit}) async {
      decoder.previews.add(await image(tester));
      final rendered = <PixelBuffer>[];
      final c = await pumpApp(tester, overrides: [
        ...fakeCheckOverrides(
          image: await image(tester),
          result: const Measured(MeasuredOutput(bytes: 48200, width: 30, height: 30, format: OutputFormat.jpeg, hasAlpha: false)),
        ),
        compressionControllerProvider.overrideWith(() => compression),
        cropRenderProvider.overrideWithValue((req, cancel) async {
          renders?.add(req);
          final p = TestPixels(req.target.width, req.target.height, 3, Uint8List(req.target.width * req.target.height * 3),
              hasTransparency: false);
          rendered.add(p);
          return RenderOk(p);
        }),
      ]);
      await deliver(tester, const Picked(uri: _uri, origin: PickOrigin.gallery));
      c.read(targetFormProvider.notifier).fill(typed);
      openCropStep(tester.element(find.byType(TargetScreen)), c.read(pickControllerProvider).current!, png);
      await tester.pumpAndSettle();
      beforeFit?.call(c);
      if (fit) {
        c.read(cropControllerProvider.notifier).setMode(FitMode.fit); // 40x30 into 30x30: borders top and bottom
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      return (c, rendered);
    }

    // FEAT-015-T21 (FR-10, FR-11, AC-4.1 to AC-4.3): Try Fill after a Fit failure with borders.
    const borders = {Notice.bordersAdded};
    final tryFill = find.text('Try Fill');

    testWidgets('AC-4.1, AC-4.2: Fit with borders and BELOW_MIN offers Try Fill; the tap restores the Fill crop, runs nothing',
        (tester) async {
      final renders = <RenderRequest>[];
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.belowMin, dir: Direction.tooSmall, notices: borders),
        (r) => fail(r, out.Reason.belowMin, dir: Direction.tooSmall),
      ]);
      CropRect? moved;
      final (c, _) = await onFailure(tester, compression, fit: true, renders: renders, beforeFit: (c) {
        c.read(cropControllerProvider.notifier).drag(-3, 0); // an earlier Fill crop to restore
        moved = c.read(cropControllerProvider)!.cropRect;
      });
      expect(renders.single.mode, FitMode.fit);
      expect(tryFill, findsOneWidget);
      expect(find.text('It may help. Fill crops the edges.'), findsOneWidget);

      await tester.tap(tryFill);
      await tester.pumpAndSettle();
      expect(find.byType(CropScreen), findsOneWidget);
      expect(find.byType(ResultScreen), findsNothing);
      final s = c.read(cropControllerProvider)!;
      expect(s.mode, FitMode.fill);
      expect(s.cropRect, moved, reason: 'AC-4.2: the earlier Fill crop is restored');
      expect(compression.requests, hasLength(1), reason: 'no compression until Continue');
      expect(c.read(suggestionControllerProvider).tried, contains((format: OutputFormat.png, fit: true)));
      expect(c.read(suggestionControllerProvider).switches, 1);

      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(compression.requests, hasLength(2));
      expect(renders.last.mode, FitMode.fill);
      expect(tryFill, findsNothing, reason: 'FR-11: never Fill to Fit');
    });

    for (final (name, fit, reason, notices) in [
      ('Fill and BELOW_MIN', false, out.Reason.belowMin, const <Notice>{}),
      ('Fit without borders and BELOW_MIN', true, out.Reason.belowMin, const <Notice>{}),
      ('Fit with borders and ABOVE_MAX', true, out.Reason.aboveMax, borders),
      ('Fit with borders and PNG_ABOVE_MAX', true, out.Reason.pngAboveMax, borders),
      ('Fit with borders and TOO_DEGRADED', true, out.Reason.tooDegraded, borders),
    ]) {
      testWidgets('AC-4.3: no Try Fill for $name', (tester) async {
        final small = reason == out.Reason.belowMin;
        await onFailure(
            tester,
            _ScriptedCompression([
              (r) => fail(r, reason, dir: small ? Direction.tooSmall : Direction.tooBig, notices: notices),
            ]),
            fit: fit);
        expect(find.byType(FailureSuggestions), findsOneWidget);
        expect(tryFill, findsNothing);
      });
    }

    testWidgets('PNG, then JPEG, then Fill: the chain stops at 2 switches', (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngBelowMin, dir: Direction.tooSmall, notices: borders),
        (r) => fail(r, out.Reason.belowMin, dir: Direction.tooSmall, notices: borders),
        (r) => fail(r, out.Reason.pngBelowMin, dir: Direction.tooSmall),
      ]);
      final (c, _) = await onFailure(tester, compression, fit: true);
      expect(find.text('Make a JPEG instead'), findsOneWidget);
      expect(tryFill, findsOneWidget);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();
      expect(compression.requests.last.format, OutputFormat.jpeg);
      expect(tryFill, findsOneWidget, reason: 'the JPEG run in Fit failed too small with borders');
      await tester.tap(tryFill);
      await tester.pumpAndSettle();
      expect(c.read(suggestionControllerProvider).switches, 2);
      expect(c.read(suggestionControllerProvider).tried,
          containsAll([(format: OutputFormat.png, fit: true), (format: OutputFormat.jpeg, fit: true)]));
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(compression.requests, hasLength(3));
      expect(find.text('Make a JPEG instead'), findsNothing, reason: 'at most two switches');
      expect(find.textContaining("We've tried the options"), findsOneWidget);
    });

    testWidgets(
        'PNG too big: JPEG switch re-renders, runs a JPEG once, shows the format-change notice; rows compare to JPEG (AC-2.2, AC-2.4)',
        (tester) async {
      final handle = tester.ensureSemantics();
      final compression = _ScriptedCompression([(r) => fail(r, out.Reason.pngAboveMax), succeed({Notice.formatChanged})]);
      final (c, rendered) = await onFailure(tester, compression);
      expect(find.text('Make a JPEG instead'), findsOneWidget);

      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();

      expect(compression.requests, hasLength(2));
      final switched = compression.requests.last;
      expect((switched.format, switched.formatSwitched, switched.probe), (OutputFormat.jpeg, true, false));
      expect((switched.minKb, switched.maxKb), (20, 50));
      expect(rendered, hasLength(2), reason: 'the same crop rendered again (FR-6)');
      expect(switched.pixels, same(rendered.last));
      expect(c.read(suggestionControllerProvider).tried, contains((format: OutputFormat.png, fit: false)));
      expect(c.read(suggestionControllerProvider).switching, isFalse);

      expect(find.byType(ExportPanel), findsOneWidget, reason: 'the JPEG file meets the run spec (FR-7)');
      final rows = tester
          .widgetList<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.excludeSemantics && w.properties.label != null))
          .map((s) => s.properties.label!.replaceAll(RegExp('[\u2066-\u2069]'), ''));
      expect(rows, contains('Format: target JPEG, this file JPEG, Meets.'));
      expect(find.text('You changed the format from PNG to JPEG. Check that your form allows it.'), findsOneWidget);

      // AC-2.4: nothing writes the switched format back; the next photo's target step still says PNG.
      expect(c.read(targetFormProvider).input, typed);
      handle.dispose();
    });

    testWidgets('signature PNG too small: switch gives format change first, then padding (AC-3.2, notice order)', (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngBelowMin, dir: Direction.tooSmall),
        succeed({Notice.paddingAdded, Notice.formatChanged}),
      ]);
      await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();
      final format = find.textContaining('You changed the format');
      final padding = find.textContaining('Padding was added');
      expect(format, findsOneWidget);
      expect(padding, findsOneWidget);
      expect(tester.getTopLeft(format).dy, lessThan(tester.getTopLeft(padding).dy));
    });

    testWidgets('Cancel during the switched run lands on crop with the PNG target; Continue runs PNG again (AC-2.5)',
        (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngAboveMax),
        (r) => CompressionRunning(pass: 1, maxPasses: 8, minKb: r.minKb, maxKb: r.maxKb),
        (r) => fail(r, out.Reason.pngAboveMax),
      ]);
      await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(compression.cancels, 1);
      expect(find.byType(CropScreen), findsOneWidget);
      expect(find.byType(ResultScreen), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      final again = compression.requests.last;
      expect((again.format, again.formatSwitched), (OutputFormat.png, false));
      expect(find.text('Make a JPEG instead'), findsOneWidget, reason: 'a cancelled JPEG run is not tried');
    });

    testWidgets('a switched run that fails offers no JPEG; none-left when nothing remains; Choose another clears (AC-7.2)',
        (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngBelowMin, dir: Direction.tooSmall),
        (r) => fail(r, out.Reason.belowMin, dir: Direction.tooSmall, probe: JpegProbe.notRun),
      ]);
      final (c, _) = await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();
      expect(compression.requests.last.formatSwitched, isTrue);
      expect(find.text('Make a JPEG instead'), findsNothing);
      expect(find.text("We've tried the options we can. Check the limits on your form."), findsOneWidget);

      await tester.tap(find.text('Choose another photo'));
      await settle(tester);
      expect(c.read(suggestionControllerProvider).tried, isEmpty);
      expect(c.read(suggestionControllerProvider).switches, 0);
      expect(c.read(pickControllerProvider).current, isNull);
      expect(find.byType(PickScreen), findsOneWidget);
    });

    testWidgets(
        'Edit target returns to the same target step: typed values and photo kept, nothing prefilled (AC-5.1, FR-12, AC-5.2)',
        (tester) async {
      final compression = _ScriptedCompression([(r) => fail(r, out.Reason.pngAboveMax)]);
      final (c, _) = await onFailure(tester, compression);
      final targetState = tester.state(find.byType(TargetScreen, skipOffstage: false));
      c.read(suggestionControllerProvider.notifier).markTried(OutputFormat.png, fit: false);

      await tester.tap(find.text('Edit target'));
      await tester.pumpAndSettle();
      expect(find.byType(TargetScreen), findsOneWidget);
      expect(find.byType(CropScreen), findsNothing);
      expect(find.byType(ResultScreen), findsNothing);
      expect(tester.state(find.byType(TargetScreen)), same(targetState), reason: 'the same step, so typed text stays');
      expect(c.read(targetFormProvider).input, typed, reason: 'no KB or W×H value written');
      expect(c.read(pickControllerProvider).current, isNotNull);
      expect(compression.cancels, 1, reason: 'the failure is dropped with the result route');
      expect(c.read(suggestionControllerProvider).tried, isEmpty);
    });

    // FEAT-015-T17 robustness (FR-22, FR-24, AC-7.3, AC-7.5, AC-9.4).

    int items(WidgetTester tester) => tester.widget<FailureSuggestions>(find.byType(FailureSuggestions)).suggestions.items.length;

    Future<void> relocale(WidgetTester tester, String locale) async {
      final scope = tester.widget<ProviderScope>(find.byType(ProviderScope));
      await tester.pumpWidget(ProviderScope(overrides: scope.overrides, child: ExactSizeApp(locale: Locale(locale))));
      await tester.pumpAndSettle();
    }

    testWidgets('rotation, 200% font and en to ar keep items, tried list and notices; no new run (FR-22)', (tester) async {
      final compression = _ScriptedCompression([(r) => fail(r, out.Reason.pngAboveMax), succeed({Notice.formatChanged})]);
      final (c, _) = await onFailure(tester, compression);
      c.read(suggestionControllerProvider.notifier).markTried(OutputFormat.png, fit: false);
      final tried = c.read(suggestionControllerProvider).tried;
      expect(items(tester), 2);

      tester.view.physicalSize = const Size(800, 360); // landscape
      await tester.pumpAndSettle();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await relocale(tester, 'ar');
      expect(tester.takeException(), isNull);
      expect(items(tester), 2);
      expect(c.read(suggestionControllerProvider).tried, tried);
      expect(compression.requests, hasLength(1), reason: 'no new run or probe');

      await relocale(tester, 'en');
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.swap_horiz), findsOneWidget);

      tester.view.physicalSize = const Size(800, 360);
      await relocale(tester, 'ar');
      expect(find.byIcon(Icons.swap_horiz), findsOneWidget, reason: 'the format-change notice stays');
      expect(find.byType(ExportPanel), findsOneWidget);
      expect(compression.requests, hasLength(2));
    });

    testWidgets('two taps on "Make a JPEG instead" within one frame start one run (AC-7.5, FR-24)', (tester) async {
      final compression = _ScriptedCompression([(r) => fail(r, out.Reason.pngAboveMax), succeed({Notice.formatChanged})]);
      final (c, rendered) = await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.tap(find.text('Make a JPEG instead'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(compression.requests, hasLength(2), reason: 'the failed run and one switched run');
      expect(rendered, hasLength(2));
      expect(c.read(suggestionControllerProvider).switches, 1);
    });

    testWidgets('a 4-tap sequence (JPEG, Back, Continue, any switch) never runs a (format, mode) pair twice (AC-7.3)',
        (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngAboveMax),
        (r) => fail(r, out.Reason.aboveMax, probe: JpegProbe.notRun),
        (r) => fail(r, out.Reason.pngAboveMax),
      ]);
      await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead')); // tap 1
      await tester.pumpAndSettle();
      expect(find.text('Make a JPEG instead'), findsNothing);
      await tester.tap(find.text('Back')); // tap 2: crop, tried list kept (OQ-T4)
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue')); // tap 3: the entered PNG again
      await tester.pumpAndSettle();
      expect(find.text('Make a JPEG instead'), findsNothing, reason: 'JPEG already ran for this photo and spec'); // tap 4 has no switch
      final switched = [
        for (final r in compression.requests)
          if (r.formatSwitched) r.format,
      ];
      expect(switched, [OutputFormat.jpeg]);
    });

    testWidgets('operator handover: the second photo\'s failure screen shows nothing from the first (AC-9.4)', (tester) async {
      final compression = _ScriptedCompression([
        (r) => fail(r, out.Reason.pngBelowMin, dir: Direction.tooSmall),
        (r) => fail(r, out.Reason.belowMin, dir: Direction.tooSmall, probe: JpegProbe.notRun),
        (r) => fail(r, out.Reason.pngAboveMax),
      ]);
      final (c, _) = await onFailure(tester, compression);
      await tester.tap(find.text('Make a JPEG instead'));
      await tester.pumpAndSettle();
      expect(find.textContaining("We've tried the options"), findsOneWidget);

      // A new share arrives on the failure screen; the next customer goes through target and crop.
      decoder.previews.add(await image(tester));
      await deliver(tester, const Picked(uri: _uri, origin: PickOrigin.share));
      // target step, typed values reused; FEAT-010's More options row can push Continue below the fold
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      if (find.byType(CropScreen).evaluate().isEmpty) {
        openCropStep(tester.element(find.byType(TargetScreen)), c.read(pickControllerProvider).current!, png);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();

      expect(compression.requests.last.formatSwitched, isFalse);
      expect(find.textContaining("We've tried the options"), findsNothing);
      expect(find.text('Make a JPEG instead'), findsOneWidget);
      expect(c.read(suggestionControllerProvider).switches, 0);
    });

    test('no FEAT-015 code writes a target value (AC-5.2)', () {
      for (final path in [
        'lib/app_flow.dart',
        'lib/features/export/presentation/result_screen.dart',
        'lib/features/compression/presentation/failure_suggestions.dart',
        'lib/features/compression/presentation/suggestion_controller.dart',
        'lib/features/compression/domain/suggestions.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, isNot(contains('targetFormProvider')), reason: path);
        expect(src, isNot(matches(RegExp(r'\.(setText|setFormat|fill|usePhotoSize)\('))), reason: path);
      }
    });
  });
}
