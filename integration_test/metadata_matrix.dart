import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart' show OutputFormat;
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/data/source_probe.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test_support/fit_nfr3.dart';
import '../tool/metadata/check_output.dart';

/// FEAT-018-T06 (FR-3, FR-5, FR-6, NFR-2, NFR-8): seeded sources through the real probe,
/// crop render and compression, each to JPEG and PNG; every output passes the allow-list,
/// the signature scan and the canary scan. Run through crop_data_matrix.dart. Prints row IDs
/// and PASS / N/A only, never a value or a canary token.
const _cameraAuthority = 'content://com.trinomiallabs.exactsize.camera';
const _target = Target(120, 80);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory fixtures;
  late Directory cameraDir;
  setUpAll(() async {
    fixtures = Directory('${(await getApplicationSupportDirectory()).path}/fixtures');
    for (var i = 0; i < 600 && !File('${fixtures.path}/.ready').existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(File('${fixtures.path}/.ready').existsSync(), isTrue, reason: 'fixtures were not pushed');
    cameraDir = Directory('${(await getTemporaryDirectory()).path}/camera');
    await cameraDir.create(recursive: true);
  });

  SourceHandle file(String name) => SourceHandle(File('${fixtures.path}/$name').uri.toString());

  /// The camera file route: a capture-like copy opened through the app's FileProvider.
  SourceHandle camera(String name) {
    final r = Random.secure();
    final copy = '${List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}.jpg';
    File('${fixtures.path}/$name').copySync('${cameraDir.path}/$copy');
    addTearDown(() => File('${cameraDir.path}/$copy').deleteSync());
    return SourceHandle('$_cameraAuthority/camera/$copy');
  }

  /// Probe, default crop render at 120×80 (Fit: the whole image into [target]), compress.
  /// Null when the probe refuses [h] with UNSUPPORTED_INPUT and [mayBeUnsupported] (HEIC on
  /// an API without a decoder).
  Future<ReadyToWrite?> output(String row, SourceHandle h, OutputFormat format,
      {int? dpi, bool mayBeUnsupported = false, FitMode mode = FitMode.fill, Target target = _target}) async {
    final p = await const SourceProbe().probe(h);
    if (p is ProbeErr && mayBeUnsupported && p.reason == Reason.unsupportedInput) return null;
    expect(p, isA<ProbeOk>(), reason: '$row probe ${p is ProbeErr ? p.reason.code : ''}');
    final info = (p as ProbeOk).info;
    final (ow, oh) = CropMath.orientedSize(info, 0);
    final r = await const CropRenderer().render(RenderRequest(
        src: h,
        info: info,
        cropRect: mode == FitMode.fit
            ? CropRect(0, 0, ow, oh)
            : CropMath.toCropRect(CropMath.initial(info, target), info, target),
        quarterTurns: 0,
        target: target,
        mode: mode));
    expect(r, isA<RenderOk>(), reason: '$row render ${r is RenderErr ? r.reason.code : ''}');
    if (mode == FitMode.fit) expect((r as RenderOk).pixels.hasBorders, isTrue, reason: '$row hasBorders');
    final plan = await const CompressionRunner().run(CompressionRequest(
        pixels: (r as RenderOk).pixels, maxKb: format == OutputFormat.png ? 200 : 60, format: format, dpi: dpi));
    expect(plan, isA<ReadyToWrite>(), reason: '$row compress');
    return plan as ReadyToWrite;
  }

  void expectClean(String row, ReadyToWrite out) {
    final problems = [...checkFile(out.bytes), ...signatureHits(out.bytes), ...canaryHits(out.bytes)];
    expect(problems.map(describe), isEmpty, reason: row);
  }

  String colour(img.Pixel p) {
    final (r, g, b) = (p.r.toInt(), p.g.toInt(), p.b.toInt());
    if (r > 180 && g < 110 && b < 110) return 'red';
    if (g > 140 && r < 110 && b < 130) return 'green';
    if (b > 170 && r < 110) return 'blue';
    if (r > 190 && g > 170 && b < 110) return 'yellow';
    return 'other';
  }

  testWidgets('metadata matrix: every output carries no metadata and orientation is in the pixels', (_) async {
    var rows = 0, heicRows = 0;
    final formats = OutputFormat.values;

    // FR-6 file route, FR-3 canaries, NFR-2 determinism; AC-2.3 and AC-2.4.
    for (final name in ['meta_camera.jpg', 'meta_trailer.jpg', 'meta_text.png', 'orient_missing.jpg']) {
      for (final f in formats) {
        final row = 'file:$name:${f.name}';
        final a = (await output(row, file(name), f))!;
        expectClean(row, a);
        if (f == OutputFormat.jpeg) expect(a.bytes.sublist(a.bytes.length - 2), [0xFF, 0xD9], reason: '$row ends at EOI');
        if (name.startsWith('meta_')) {
          final b = (await output(row, file(name), f))!;
          expect(sha256.convert(b.bytes), sha256.convert(a.bytes), reason: '$row NFR-2');
        }
        rows++;
        // ignore: avoid_print
        print('FEAT-018 $row PASS');
      }
    }

    // FR-6 camera route through the FileProvider content:// URI.
    for (final f in formats) {
      final row = 'camera:meta_camera.jpg:${f.name}';
      expectClean(row, (await output(row, camera('meta_camera.jpg'), f))!);
      rows++;
      // ignore: avoid_print
      print('FEAT-018 $row PASS');
    }

    // FR-8 on the real path: DPI set, still only density fields or one pHYs.
    for (final f in formats) {
      final row = 'dpi300:meta_camera.jpg:${f.name}';
      expectClean(row, (await output(row, file('meta_camera.jpg'), f, dpi: 300))!);
      rows++;
      // ignore: avoid_print
      print('FEAT-018 $row PASS');
    }

    // FR-5 and AC-3.2: orientation applied to pixels, no tag left.
    for (final n in [1, 2, 3, 4, 5, 6, 7, 8, 0, 9]) {
      final name = 'orient_${n}_exif.jpg';
      for (final f in formats) {
        final row = 'orient:$name:${f.name}';
        final out = (await output(row, file(name), f))!;
        expectClean(row, out);
        final d = img.decodeImage(out.bytes)!;
        expect((d.width, d.height), (120, 80), reason: row);
        final got = [for (final (x, y) in [(24, 16), (96, 16), (24, 64), (96, 64)]) colour(d.getPixel(x, y))];
        expect(got, ['red', 'green', 'blue', 'yellow'], reason: '$row upright');
        rows++;
        // ignore: avoid_print
        print('FEAT-018 $row PASS');
      }
    }

    // FR-6 HEIC where the device decodes it (AC-2.1); counted apart.
    for (final f in formats) {
      final row = 'file:meta_camera.heic:${f.name}';
      final out = await output(row, file('meta_camera.heic'), f, mayBeUnsupported: true);
      if (out == null) {
        // ignore: avoid_print
        print('FEAT-018 $row N/A on this API');
        continue;
      }
      expectClean(row, out);
      final d = img.decodeImage(out.bytes)!;
      expect(colour(d.getPixel(24, 16)), 'red', reason: '$row upright');
      heicRows++;
      // ignore: avoid_print
      print('FEAT-018 $row PASS');
    }

    // FEAT-008-T08 (FR-35, AC-11.1, FR-12, NFR-3): Fit outputs pass the same allow-list,
    // signature and canary scans; two renders are byte-identical; borders stay white
    // beyond the measured JPEG distance (exact in PNG).
    const fitTarget = Target(120, 160); // taller than every source: top and bottom borders
    void expectWhiteBorders(String row, ReadyToWrite out, FitLayout l, OutputFormat f) {
      final d = img.decodeImage(out.bytes)!;
      var bad = 0;
      for (var y = 0; y < d.height; y++) {
        for (var x = 0; x < d.width; x++) {
          final k = max(max(l.x - x, x - (l.x + l.w - 1)), max(l.y - y, y - (l.y + l.h - 1)));
          if (k <= 0 || (f == OutputFormat.jpeg && k < nfr3Distance)) continue;
          final p = d.getPixel(x, y);
          final floor = f == OutputFormat.png ? 255 : 250;
          if (p.r < floor || p.g < floor || p.b < floor) bad++;
        }
      }
      expect(bad, 0, reason: '$row NFR-3');
    }

    for (final name in ['meta_camera.jpg', 'meta_trailer.jpg', 'meta_text.png', 'orient_missing.jpg']) {
      for (final f in formats) {
        final row = 'fit:$name:${f.name}';
        final a = (await output(row, file(name), f, mode: FitMode.fit, target: fitTarget))!;
        expectClean(row, a);
        if (f == OutputFormat.png) expect(String.fromCharCodes(a.bytes).contains('bKGD'), isFalse, reason: '$row no bKGD');
        final b = (await output(row, file(name), f, mode: FitMode.fit, target: fitTarget))!;
        expect(sha256.convert(b.bytes), sha256.convert(a.bytes), reason: '$row FR-12');
        final info = ((await const SourceProbe().probe(file(name))) as ProbeOk).info;
        final (ow, oh) = CropMath.orientedSize(info, 0);
        expectWhiteBorders(row, a, FitMath.layout(ow, oh, fitTarget), f);
        rows++;
        // ignore: avoid_print
        print('FEAT-008 $row PASS');
      }
    }

    // FR-14 on device: EXIF 6 and 8 give side borders on a landscape target, image upright.
    const wide = Target(240, 80);
    for (final n in [6, 8]) {
      final name = 'orient_${n}_exif.jpg';
      for (final f in formats) {
        final row = 'fit-orient:$name:${f.name}';
        final out = (await output(row, file(name), f, mode: FitMode.fit, target: wide))!;
        expectClean(row, out);
        final l = FitMath.layout(120, 80, wide);
        expect((l.axis, l.x, l.w), (BorderAxis.sides, 60, 120), reason: row);
        final d = img.decodeImage(out.bytes)!;
        final got = [for (final (x, y) in [(24, 16), (96, 16), (24, 64), (96, 64)]) colour(d.getPixel(l.x + x, y))];
        expect(got, ['red', 'green', 'blue', 'yellow'], reason: '$row upright');
        final again = (await output(row, file(name), f, mode: FitMode.fit, target: wide))!;
        expect(sha256.convert(again.bytes), sha256.convert(out.bytes), reason: '$row FR-12');
        expectWhiteBorders(row, out, l, f);
        rows++;
        // ignore: avoid_print
        print('FEAT-008 $row PASS');
      }
    }

    // NFR-8: 4 sources × 2 + camera × 2 + 10 orientations × 2 + 2 DPI rows; FEAT-008 adds
    // 4 Fit sources × 2 + 2 Fit orientations × 2.
    expect(rows, greaterThanOrEqualTo(44));
    // ignore: avoid_print
    print('FEAT-018 rows=$rows heic=$heicRows');
  });
}
