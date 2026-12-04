import 'dart:ffi';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:es_codec/es_codec.dart' show androidSdkInt;
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/crop/data/crop_renderer.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/data/source_probe.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/features/crop/data/fill_sha_baseline.dart';

/// FEAT-008-T03 (gate G1, FR-2, tech R3): the device half of the Fill
/// regression gate. Each row renders a pushed crop fixture through the real
/// `CropRenderer` in Fill at its initial crop and hashes the W×H×channels
/// buffer. On a device listed in `fillShaRecordedDevices`, every row must equal
/// the baseline (a missing row fails). On any other device the rows print
/// `FILL-SHA <key> <sha>` and pass, for recording. Row IDs and hashes only.
/// Run through crop_data_matrix.dart.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  setUpAll(() async {
    dir = Directory('${(await getApplicationSupportDirectory()).path}/fixtures');
    for (var i = 0; i < 600 && !File('${dir.path}/.ready').existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(File('${dir.path}/.ready').existsSync(), isTrue, reason: 'fixtures were not pushed');
  });

  // (row ID, fixture, manual turns, W, H).
  final rows = [
    for (var n = 1; n <= 8; n++) ('jpeg_exif$n', 'orient_${n}_exif.jpg', 0, 97, 61),
    ('heic_1', 'orient_1.heic', 0, 97, 61),
    ('heic_exif6', 'orient_6_exif_only.heic', 0, 97, 61),
    ('heic_irot7', 'orient_7_irot_only.heic', 0, 97, 61),
    ('jpeg_turn1', 'orient_1_exif.jpg', 1, 61, 97),
    ('jpeg_exif6_turn3', 'orient_6_exif.jpg', 3, 300, 200),
    ('jpeg_upscaled', 'orient_1_exif.jpg', 0, 1500, 1000),
    ('png_alpha', 'alpha_partial.png', 0, 97, 61),
    ('png_opaque', 'alpha_opaque.png', 0, 97, 61),
    ('png_zone', 'chart_zone_plate.png', 0, 151, 101),
    ('png_diagonal', 'chart_diagonal.png', 0, 150, 100),
    ('png_diagonal_turn2', 'chart_diagonal.png', 2, 33, 47),
  ];

  testWidgets('Fill renders equal the recorded device baseline', (_) async {
    final device = 'api${androidSdkInt()}-${Abi.current()}';
    final actual = <String, String>{};
    for (final (row, name, turns, w, h) in rows) {
      final src = SourceHandle(File('${dir.path}/$name').uri.toString());
      final info = ((await const SourceProbe().probe(src)) as ProbeOk).info;
      final t = Target(w, h);
      final r = await const CropRenderer().render(RenderRequest(
          src: src,
          info: info,
          cropRect: CropMath.toCropRect(CropMath.initial(info, t, quarterTurns: turns), info, t),
          quarterTurns: turns,
          target: t));
      expect(r, isA<RenderOk>(), reason: row);
      final b = (r as RenderOk).pixels as NativePixelBuffer;
      actual['$device:$row'] = sha256.convert(b.bytes.sublist(0, b.width * b.height * b.channels)).toString();
      b.free();
    }

    if (!fillShaRecordedDevices.contains(device)) {
      // ignore: avoid_print
      actual.forEach((k, v) => print('FILL-SHA $k $v'));
      return;
    }
    final recorded = {for (final e in fillShaBaseline.entries) if (e.key.startsWith('$device:')) e.key: e.value};
    final bad = [...fillShaMismatches(actual, recorded), ...recorded.keys.where((k) => !actual.containsKey(k))];
    final caught = fillShaMismatches(actual, fillShaPlanted(recorded, recorded.keys.first)).length == 1;
    // ignore: avoid_print
    print('FILL-SHA $device ${bad.isEmpty && caught ? 'PASS' : 'FAIL ${bad.join(' ')}'}');
    expect(bad, isEmpty);
    expect(caught, isTrue, reason: 'a planted one-digit change must be caught');
  });
}
