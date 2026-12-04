import 'dart:io';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/data/preview_decoder.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/data/source_probe.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart' hide Reason;
import 'package:exact_size/features/preview/data/file_output_measurer.dart';
import 'package:exact_size/features/preview/domain/measured_output.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

import '../test_support/compression_runner_cases.dart';
import '../test_support/synthetic_images.dart';

/// FEAT-004-T25 / AC-6.2: compression completes with networking off. Runs
/// only with --dart-define=OFFLINE=true, after tool/run_offline_test.sh has
/// turned networking off; the first check proves it is off.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const offline = bool.fromEnvironment('OFFLINE');

  const skip = offline ? null : 'needs --dart-define=OFFLINE=true with networking off (tool/run_offline_test.sh)';

  // Test-only probe: the lookup must fail, or the device is still online.
  Future<void> expectOffline() =>
      expectLater(InternetAddress.lookup('example.com').timeout(const Duration(seconds: 10)), throwsA(anything));

  test('JPEG and PNG compression complete with no network', () async {
    await expectOffline();

    final cache = Directory.systemTemp.createTempSync('exactsize_offline_');
    final service = CompressionService(const CompressionRunner(), TempFiles(cache));
    for (final (format, maxKb) in [(OutputFormat.jpeg, 50), (OutputFormat.png, 500)]) {
      final r = await service.compress(
          CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: maxKb, format: format));
      expect(r, isA<CompressionSuccess>(), reason: format.name);
    }
    cache.deleteSync(recursive: true);
  }, skip: offline ? false : skip);

  // FEAT-016-T10 (FR-16): the crop and check stages run with networking off too.
  testWidgets('crop to compression: a synthetic JPEG is probed, cropped and compressed with no network', (_) async {
    await expectOffline();
    final cache = Directory.systemTemp.createTempSync('exactsize_offline_crop_');
    final picture = img.Image(width: 800, height: 600);
    for (final px in picture) {
      px.setRgb(px.x * 255 ~/ 800, px.y * 255 ~/ 600, 128); // synthetic gradient
    }
    final source = File('${cache.path}/source.jpg')..writeAsBytesSync(img.encodeJpg(picture, quality: 90));
    final handle = SourceHandle(source.uri.toString());
    final probe = await const SourceProbe().probe(handle);
    expect(probe, isA<ProbeOk>());
    final info = (probe as ProbeOk).info;
    const target = Target(300, 300);
    final render = await const CropRenderer().render(RenderRequest(
        src: handle,
        info: info,
        cropRect: CropMath.toCropRect(CropMath.initial(info, target), info, target),
        quarterTurns: 0,
        target: target));
    expect(render, isA<RenderOk>());
    final service = CompressionService(const CompressionRunner(), TempFiles(cache));
    final result = await service.compress(
        CompressionRequest(pixels: (render as RenderOk).pixels, maxKb: 50, format: OutputFormat.jpeg));
    expect(result, isA<CompressionSuccess>());
    cache.deleteSync(recursive: true);
  }, skip: skip != null);

  // FEAT-008-T19 (FR-36, NFR-10): Fit crops and pads on the device with networking off, with no network wait.
  testWidgets('crop with Fit: a synthetic JPEG is padded to W×H and compressed with no network', (_) async {
    await expectOffline();
    final cache = Directory.systemTemp.createTempSync('exactsize_offline_fit_');
    final picture = img.Image(width: 600, height: 800);
    for (final px in picture) {
      px.setRgb(px.x * 255 ~/ 600, px.y * 255 ~/ 800, 128); // synthetic gradient
    }
    final source = File('${cache.path}/source.jpg')..writeAsBytesSync(img.encodeJpg(picture, quality: 90));
    final handle = SourceHandle(source.uri.toString());
    final info = ((await const SourceProbe().probe(handle)) as ProbeOk).info;
    const target = Target(400, 300);
    final clock = Stopwatch()..start();
    final render = await const CropRenderer().render(RenderRequest(
        src: handle,
        info: info,
        cropRect: CropRect(0, 0, info.rawWidth, info.rawHeight),
        quarterTurns: 0,
        target: target,
        mode: FitMode.fit));
    expect(render, isA<RenderOk>());
    final pixels = (render as RenderOk).pixels;
    expect((pixels.width, pixels.height, pixels.hasBorders), (400, 300, true));
    final service = CompressionService(const CompressionRunner(), TempFiles(cache));
    final result = await service.compress(CompressionRequest(pixels: pixels, maxKb: 50, format: OutputFormat.jpeg));
    expect(result, isA<CompressionSuccess>());
    expect((result as CompressionSuccess).notices, contains(Notice.bordersAdded));
    expect(clock.elapsed, lessThan(const Duration(seconds: 10)), reason: 'no network wait');
    cache.deleteSync(recursive: true);
  }, skip: skip != null);

  testWidgets('preview check: the output is measured and decoded with no network', (_) async {
    await expectOffline();
    final cache = Directory.systemTemp.createTempSync('exactsize_offline_check_');
    final service = CompressionService(const CompressionRunner(), TempFiles(cache));
    final result = await service.compress(
        CompressionRequest(pixels: syntheticBuffer(320, 240), maxKb: 50, format: OutputFormat.jpeg));
    expect(result, isA<CompressionSuccess>());
    final success = result as CompressionSuccess;
    final measured = await const FileOutputMeasurer().measure(success.tempFilePath, expectedBytes: success.sizeBytes);
    expect(measured, isA<Measured>());
    final output = (measured as Measured).output;
    expect((output.width, output.height, output.bytes), (320, 240, success.sizeBytes));
    final preview = await const PreviewDecoder().decode(
        SourceHandle(Uri.file(success.tempFilePath).toString()),
        SourceInfo(
            rawWidth: output.width,
            rawHeight: output.height,
            mime: 'image/jpeg',
            exifOrientation: 1,
            isAnimated: false,
            hasAlpha: output.hasAlpha,
            decodePath: DecodePath.region),
        maxSide: 1080);
    expect(preview, isA<PreviewOk>());
    (preview as PreviewOk).image.dispose();
    cache.deleteSync(recursive: true);
  }, skip: skip != null);
  // FEAT-015-T19 (NFR-5, AC-9.2): the probe and the JPEG switch need no network. A failed PNG,
  // its probe and the switched JPEG run finish well inside the probe time box (no network wait).
  for (final (row, w, h, minKb, maxKb, reason, notice) in [
    ('PNG too big -> JPEG switch', 640, 480, null, 25, Reason.pngAboveMax, Notice.formatChanged),
    ('signature PNG too small -> JPEG switch', 400, 150, 80, 100, Reason.pngBelowMin, Notice.paddingAdded),
  ]) {
    test('FEAT-015 airplane: $row', () async {
      await expectOffline();
      final cache = Directory.systemTemp.createTempSync('exactsize_offline_f015_');
      final service = CompressionService(const CompressionRunner(), TempFiles(cache));
      NativePixelBuffer pixels() => NativePixelBuffer.allocate(width: w, height: h, channels: 3, hasTransparency: false)
        ..bytes.setAll(0, minKb == null ? syntheticPhoto(w, h) : syntheticSignature(w, h));
      final clock = Stopwatch()..start();
      final png = await service.compress(CompressionRequest(pixels: pixels(), minKb: minKb, maxKb: maxKb, format: OutputFormat.png));
      expect(png, isA<CompressionFailure>());
      expect((png as CompressionFailure).reason, reason);
      expect(png.probe, anyOf(JpegProbe.fits, JpegProbe.fitsLowQuality), reason: 'probe ran offline');
      final jpeg = await service.compress(CompressionRequest(
          pixels: pixels(), minKb: minKb, maxKb: maxKb, format: OutputFormat.jpeg, formatSwitched: true, probe: false));
      clock.stop();
      expect(jpeg, isA<CompressionSuccess>());
      expect((jpeg as CompressionSuccess).notices, containsAll({Notice.formatChanged, notice}));
      expect(clock.elapsed, lessThan(const Duration(seconds: 8)), reason: 'no network wait');
      cache.deleteSync(recursive: true);
    }, skip: skip != null);
  }
}
