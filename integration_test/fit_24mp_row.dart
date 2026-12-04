import 'dart:ffi';
import 'dart:io';

import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/data/source_probe.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// FEAT-008-T19 (NFR-2, NFR-9, tech R8, R10): Fit into a 24 MP target with
/// borders on the device. The source is a synthetic gradient made at runtime
/// (never committed). Prints numbers only: no image content and no geometry of
/// a user image. Run through crop_data_matrix.dart.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fit-24mp ends in success, IMAGE_TOO_LARGE or OUT_OF_MEMORY_HANDLED', (_) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/f008_t19')..createSync(recursive: true);
    // Portrait 3:4 into a landscape 6000×4000 target: white borders at the sides.
    final picture = img.Image(width: 1200, height: 1600);
    for (final px in picture) {
      px.setRgb(px.x * 255 ~/ 1200, px.y * 255 ~/ 1600, 96);
    }
    final file = File('${dir.path}/fit_24mp_source.jpg')..writeAsBytesSync(img.encodeJpg(picture, quality: 85));
    final handle = SourceHandle(file.uri.toString());
    final info = ((await const SourceProbe().probe(handle)) as ProbeOk).info;
    const target = Target(6000, 4000);

    final rssBefore = ProcessInfo.currentRss;
    final clock = Stopwatch()..start();
    final r = await const CropRenderer().render(RenderRequest(
        src: handle,
        info: info,
        cropRect: CropRect(0, 0, info.rawWidth, info.rawHeight),
        quarterTurns: 0,
        target: target,
        mode: FitMode.fit));
    final ms = clock.elapsedMilliseconds;
    final peakMb = (ProcessInfo.maxRss - rssBefore) ~/ (1024 * 1024);
    final outcome = switch (r) {
      RenderOk(:final pixels) => () {
          expect((pixels.width, pixels.height, pixels.mode, pixels.hasBorders), (6000, 4000, FitMode.fit, true));
          (pixels as NativePixelBuffer).free();
          return 'success';
        }(),
      RenderErr(:final reason) => reason.code,
    };
    dir.deleteSync(recursive: true);

    // R10: the Dart prefill of the same 24 MP RGBA buffer, median of 5.
    final bytes = target.width * target.height * 4;
    final times = <int>[];
    final buf = malloc<Uint8>(bytes);
    try {
      for (var i = 0; i < 5; i++) {
        final sw = Stopwatch()..start();
        buf.asTypedList(bytes).fillRange(0, bytes, 255);
        times.add(sw.elapsedMicroseconds);
      }
    } finally {
      malloc.free(buf);
    }
    times.sort();
    final fillMs = times[2] / 1000;
    // ignore: avoid_print
    print('FEAT-008 fit-24mp outcome $outcome render ${ms}ms peak RSS +${peakMb}MB fillRange median ${fillMs.toStringAsFixed(1)}ms');
    expect(outcome, anyOf('success', Reason.imageTooLarge.code, Reason.outOfMemoryHandled.code));
  });
}
