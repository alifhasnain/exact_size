import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:es_codec/es_codec.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/orientation.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'fill_sha_baseline.dart';

/// FEAT-008-T03 (gate G1, FR-2): the host half of the Fill regression gate.
/// The host has no BitmapFactory, so each case decodes a crop fixture with
/// package:image and then runs the renderer's own Fill steps 2 and 6 to 8
/// (`CropRenderer._render`): initial crop, rect mapped to raw space, one strided
/// `resample` from the whole decoded image into the raw-axis target, `orient`
/// when the D4 transform is not the identity, `finishAlpha`. The device half
/// (real `CropRenderer`, BitmapFactory decode) is integration_test/fill_sha_rows.dart.
/// Prints keys and PASS/FAIL only.
void main() {
  // (fixture, EXIF orientation applied on top of the decoded pixels, manual turns, W, H).
  const cases = [
    ('orient_1_exif.jpg', 1, 0, 97, 61),
    ('orient_1_exif.jpg', 2, 0, 97, 61),
    ('orient_1_exif.jpg', 3, 0, 97, 61),
    ('orient_1_exif.jpg', 4, 0, 97, 61),
    ('orient_1_exif.jpg', 5, 0, 97, 61),
    ('orient_1_exif.jpg', 6, 0, 97, 61),
    ('orient_1_exif.jpg', 7, 0, 97, 61),
    ('orient_1_exif.jpg', 8, 0, 97, 61),
    ('orient_1_exif.jpg', 1, 1, 61, 97),
    ('orient_1_exif.jpg', 6, 3, 300, 200),
    ('orient_1_exif.jpg', 1, 0, 1500, 1000),
    ('alpha_partial.png', 1, 0, 97, 61),
    ('alpha_opaque.png', 1, 0, 97, 61),
    ('chart_zone_plate.png', 1, 0, 97, 61),
    ('chart_zone_plate.png', 1, 0, 151, 101),
    ('chart_diagonal.png', 1, 0, 150, 100),
    ('chart_diagonal.png', 8, 2, 33, 47),
  ];

  String key((String, int, int, int, int) c) => 'host:${c.$1}:e${c.$2}:r${c.$3}:${c.$4}x${c.$5}';

  final actual = <String, String>{};
  setUpAll(() {
    for (final c in cases) {
      actual[key(c)] = fillSha(c.$1, c.$2, c.$3, Target(c.$4, c.$5));
    }
  });

  test('Fill renders equal the recorded host baseline', () {
    final recorded = {for (final e in fillShaBaseline.entries) if (e.key.startsWith('host:')) e.key: e.value};
    if (recorded.isEmpty) {
      // Recording run: print the block to paste into fill_sha_baseline.dart.
      // ignore: avoid_print
      actual.forEach((k, v) => print("FILL-SHA '$k': '$v',"));
      return;
    }
    expect(recorded.keys.toSet(), actual.keys.toSet(), reason: 'every host case is recorded, and no stale key');
    final bad = fillShaMismatches(actual, recorded);
    // ignore: avoid_print
    print('FILL-SHA host ${bad.isEmpty ? 'PASS' : 'FAIL ${bad.join(' ')}'}');
    expect(bad, isEmpty);
  });

  test('a planted one-digit change in the baseline is caught', () {
    final planted = fillShaPlanted(actual, actual.keys.first);
    expect(fillShaMismatches(actual, planted), [actual.keys.first]);
  });

  test('two runs give the same hash (FR-12)', () {
    expect(fillSha('chart_zone_plate.png', 6, 1, const Target(97, 61)),
        fillSha('chart_zone_plate.png', 6, 1, const Target(97, 61)));
  });
}

/// Renderer Fill steps on host-decoded pixels; the hash covers exactly
/// W×H×channels bytes.
String fillSha(String fixture, int exif, int turns, Target t) {
  final im = img.decodeImage(File('test_support/crop_fixtures/$fixture').readAsBytesSync())!;
  final hasAlpha = im.numChannels == 4;
  final rgba = im.convert(numChannels: 4, format: img.Format.uint8).getBytes(order: img.ChannelOrder.rgba);
  final info = SourceInfo(
    rawWidth: im.width,
    rawHeight: im.height,
    mime: fixture.endsWith('.png') ? 'image/png' : 'image/jpeg',
    exifOrientation: exif,
    isAnimated: false,
    hasAlpha: hasAlpha,
    decodePath: DecodePath.region,
  );
  final rect = CropMath.toCropRect(CropMath.initial(info, t, quarterTurns: turns), info, t);
  final d4 = Orientation.fromExif(exif).then(Orientation.rotation(turns));
  final raw = d4.mapRectToRaw(rect, info.rawWidth, info.rawHeight);
  final (rw, rh) = d4.quarterTurns.isOdd ? (t.height, t.width) : (t.width, t.height);

  final stride = im.width * 4;
  final src = malloc<Uint8>(rgba.length);
  var first = malloc<Uint8>(rw * rh * 4);
  try {
    src.asTypedList(rgba.length).setAll(0, rgba);
    resample(src + raw.y * stride + raw.x * 4, raw.w, raw.h, stride, first, rw, rh, alpha: hasAlpha);
    var (w, h) = (rw, rh);
    if (!d4.isIdentity) {
      final second = malloc<Uint8>(rw * rh * 4);
      orient(first, rw, rh, 4, second, mirrored: d4.mirrored, quarterTurns: d4.quarterTurns);
      malloc.free(first);
      first = second;
      (w, h) = d4.orientedSize(rw, rh);
    }
    final channels = finishAlpha(first, w, h) ? 4 : 3;
    expect((w, h), (t.width, t.height));
    return sha256.convert(Uint8List.fromList(first.asTypedList(w * h * channels))).toString();
  } finally {
    malloc.free(src);
    malloc.free(first);
  }
}
