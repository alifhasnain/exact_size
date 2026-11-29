import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/dart_png_encoder.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/turbo_jpeg_encoder.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/compression/domain/subsampling.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/golden_cases.dart';
import '../../../test_support/synthetic_images.dart';
import '../../../tool/metadata/check_output.dart';

// FEAT-018 host checks. T02: parser and FR-12 command self-tests on planted byte buffers.
// T03: canaries present in the seeded fixtures. T04: real encoder outputs, FR-8 DPI, NFR-2.

List<int> seg(int marker, List<int> payload) {
  final len = payload.length + 2;
  return [0xFF, marker, len >> 8, len & 0xFF, ...payload];
}

List<int> app0({int units = 0, int x = 1, int y = 1, List<int> thumb = const [0, 0], List<int> extra = const []}) =>
    seg(0xE0, [...'JFIF'.codeUnits, 0, 1, 1, units, x >> 8, x & 0xFF, y >> 8, y & 0xFF, ...thumb, ...extra]);

/// A structurally valid baseline JPEG; table contents are not decoded by the checker.
Uint8List jpeg({
  List<int>? first,
  List<int> afterApp0 = const [],
  List<int> scan = const [0x12, 0x34, 0xFF, 0x00, 0x56],
  List<int> trailer = const [],
}) => Uint8List.fromList([
  0xFF, 0xD8,
  ...(first ?? app0()),
  ...afterApp0,
  ...seg(0xDB, [0, ...List.filled(64, 1)]),
  ...seg(0xC0, [8, 0, 8, 0, 8, 1, 1, 0x11, 0]),
  ...seg(0xC4, [0, 1, ...List.filled(15, 0), 0]),
  ...seg(0xDA, [1, 1, 0, 0, 63, 0]),
  ...scan,
  0xFF, 0xD9,
  ...trailer,
]);

List<int> chunk(String type, [List<int> data = const []]) =>
    [data.length >> 24, (data.length >> 16) & 0xFF, (data.length >> 8) & 0xFF, data.length & 0xFF,
     ...type.codeUnits, ...data, 0, 0, 0, 0];

final ihdr = chunk('IHDR', [0, 0, 0, 8, 0, 0, 0, 8, 8, 2, 0, 0, 0]);
final phys = chunk('pHYs', [0, 0, 11, 19, 0, 0, 11, 19, 1]);

Uint8List png({List<int> beforeIdat = const [], List<int> afterIdat = const [], List<int> trailer = const [],
    List<int> idatData = const [1, 2, 3]}) => Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  ...ihdr,
  ...beforeIdat,
  ...chunk('IDAT', idatData),
  ...afterIdat,
  ...chunk('IEND'),
  ...trailer,
]);

void expectOne(List<Problem> problems, String rule, String name) {
  expect(problems.map((p) => (p.rule, p.name)), [(rule, name)]);
}

final neutral = List.filled(8, 0x00);

void main() {
  group('valid files', () {
    test('minimal JPEG, padded COM and DPI density pass', () {
      expect(checkFile(jpeg()), isEmpty);
      expect(checkFile(jpeg(afterApp0: seg(0xFE, List.filled(40, 0x20)))), isEmpty);
      expect(checkFile(jpeg(first: app0(units: 1, x: 300, y: 300))), isEmpty);
    });

    test('minimal PNG, with and without one pHYs, passes', () {
      expect(checkFile(png()), isEmpty);
      expect(checkFile(png(beforeIdat: phys)), isEmpty);
      expect(checkFile(png(afterIdat: chunk('IDAT', [4, 5]))), isEmpty);
    });
  });

  group('FR-1 planted JPEG cases give exactly one Problem', () {
    final cases = <String, (Uint8List, String)>{
      'APP1': (jpeg(afterApp0: seg(0xE1, neutral)), 'E1'),
      'APP2': (jpeg(afterApp0: seg(0xE2, neutral)), 'E2'),
      'APP13': (jpeg(afterApp0: seg(0xED, neutral)), 'ED'),
      'APP14': (jpeg(afterApp0: seg(0xEE, neutral)), 'EE'),
      'COM not 0x20': (jpeg(afterApp0: seg(0xFE, [0x20, 0x20, 0x41])), 'FE'),
      'DRI': (jpeg(afterApp0: seg(0xDD, [0, 16])), 'DD'),
      'RST in scan': (jpeg(scan: [0x12, 0xFF, 0xD0, 0x34]), 'D0'),
      'bytes after EOI': (jpeg(trailer: [1, 2, 3]), 'D9'),
      '1x1 JFIF thumbnail': (jpeg(first: app0(thumb: [1, 1, 0, 0, 0])), 'E0'),
      'APP0 length 18': (jpeg(first: app0(extra: [0, 0])), 'E0'),
      'APP0 X differs from Y': (jpeg(first: app0(units: 1, x: 300, y: 200)), 'E0'),
      'APP0 missing': (jpeg(first: const []), 'E0'),
      'second APP0': (jpeg(afterApp0: app0()), 'E0'),
      'progressive SOF2': (jpeg(afterApp0: seg(0xC2, neutral)), 'C2'),
    };
    cases.forEach((name, c) {
      test(name, () => expectOne(checkJpeg(c.$1), 'FR-1', c.$2));
    });
  });

  group('FR-2 planted PNG cases give exactly one Problem', () {
    const banned = ['tEXt', 'zTXt', 'iTXt', 'eXIf', 'iCCP', 'sRGB', 'gAMA', 'cHRM', 'cICP', 'tIME', 'bKGD', 'iDOT'];
    for (final type in banned) {
      test(type, () => expectOne(checkPng(png(beforeIdat: chunk(type, neutral))), 'FR-2', type));
    }
    test('two pHYs', () => expectOne(checkPng(png(beforeIdat: [...phys, ...phys])), 'FR-2', 'pHYs'));
    test('pHYs after IDAT', () => expectOne(checkPng(png(afterIdat: phys)), 'FR-2', 'pHYs'));
    test('data after IEND', () => expectOne(checkPng(png(trailer: [1, 2, 3])), 'FR-2', 'IEND'));
  });

  group('FR-3 signatures', () {
    test('found in JPEG segments before SOS, not in scan data', () {
      final exif = jpeg(afterApp0: seg(0xE1, [...'Exif'.codeUnits, 0, 0]));
      expect(signatureHits(exif).map((p) => p.name), ['EXIF']);
      expect(checkJpeg(exif).map((p) => p.name), unorderedEquals(['E1', 'EXIF']));
      expect(signatureHits(jpeg(scan: '8BIMExif'.codeUnits)), isEmpty);
    });

    test('found in PNG chunks other than IDAT', () {
      final xmp = png(beforeIdat: chunk('iTXt', 'http://ns.adobe.com/xap/1.0/'.codeUnits));
      expect(signatureHits(xmp).map((p) => p.name), ['XMP']);
      expect(signatureHits(png(idatData: 'ICC_PROFILE MPF'.codeUnits)), isEmpty);
    });

    test('every signature ID is reported by name', () {
      for (final e in signatures.entries) {
        final b = jpeg(afterApp0: seg(0xE2, e.value.codeUnits));
        expect(signatureHits(b).map((p) => p.name), contains(e.key));
      }
    });
  });

  group('canaries', () {
    test('tokens are unique ASCII', () {
      expect(canaries.values.toSet(), hasLength(canaries.length));
      for (final t in canaries.values) {
        expect(t.codeUnits.every((c) => c >= 0x20 && c < 0x7F), isTrue, reason: 'ID ${canaries.keys}');
      }
    });

    test('canaryHits finds each token in bytes and in log text', () {
      for (final e in canaries.entries) {
        final log = 'I/flutter: x ${e.value} y'.codeUnits;
        expect(canaryHits(log).map((p) => p.name), [e.key]);
      }
      expect(canaryHits('I/flutter: READY'.codeUnits), isEmpty);
    });
  });

  group('NFR-8 fail closed', () {
    test('empty, unknown magic and truncated input each give one Problem', () {
      expectOne(checkFile(Uint8List(0)), 'NFR-8', 'EMPTY');
      expectOne(checkFile(Uint8List.fromList('GIF89a'.codeUnits)), 'NFR-8', 'UNKNOWN_FORMAT');
      final j = jpeg();
      expectOne(checkFile(Uint8List.sublistView(j, 0, j.length - 3)), 'NFR-8', 'TRUNCATED');
      expectOne(checkFile(Uint8List.sublistView(j, 0, 30)), 'NFR-8', 'TRUNCATED');
      final p = png();
      expectOne(checkFile(Uint8List.sublistView(p, 0, p.length - 4)), 'NFR-8', 'TRUNCATED');
    });
  });

  test('messages follow PRD section 8', () {
    expect(describe((rule: 'FR-1', name: 'E1', offset: 20)),
        'Unexpected JPEG marker 0xE1 at offset 20. See FEAT-018 FR-1.');
    expect(describe((rule: 'FR-2', name: 'tEXt', offset: 33)),
        'Unexpected PNG chunk tEXt at offset 33. See FEAT-018 FR-2.');
    expect(describe((rule: 'FR-3', name: 'GPS_AREA', offset: 0)),
        'Metadata signature or canary GPS_AREA found. See FEAT-018 FR-3.');
  });

  group('FR-12 command', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('es_meta'));
    tearDown(() => dir.deleteSync(recursive: true));

    (int, String) run(List<int> bytes) {
      final f = File('${dir.path}/[SOURCE-NAME-PLACEHOLDER].bin')..writeAsBytesSync(bytes);
      final out = StringBuffer();
      return (runCheck([f.path], out), out.toString());
    }

    test('exit 0 on a pass, 1 on a fail, 2 on an empty or missing file', () {
      expect(run(jpeg()), (0, 'PASS JPEG\n'));
      expect(run(png()), (0, 'PASS PNG\n'));
      final token = canaries['MAKE']!;
      final (code, out) = run(jpeg(afterApp0: seg(0xE1, [...'Exif'.codeUnits, 0, 0, ...token.codeUnits])));
      expect(code, 1);
      expect(out.trim().split('\n'),
          unorderedEquals(['FAIL FR-1 E1 at offset 20', 'FAIL FR-3 EXIF at offset 24', 'FAIL FR-3 MAKE at offset 30']));
      expect(out, isNot(contains('PLACEHOLDER')));
      expect(out, isNot(contains(token)));
      expect(out, isNot(contains(dir.path)));
      expect(run([]), (2, 'FAIL unreadable\n'));
      final out2 = StringBuffer();
      expect(runCheck(['${dir.path}/missing.jpg'], out2), 2);
      expect(out2.toString(), 'FAIL unreadable\n');
    });
  });

  group('T04 real encoder outputs (FR-1, FR-2, FR-4, FR-8, NFR-2)', () {
    NativePixelBuffer pixels(int w, int h, {int channels = 3, int seed = 1}) {
      final px = NativePixelBuffer.allocate(width: w, height: h, channels: channels, hasTransparency: channels == 4);
      px.bytes.setAll(0, syntheticPhoto(w, h, channels: channels, seed: seed));
      addTearDown(px.free);
      return px;
    }

    Future<ReadyToWrite> run(CompressionRequest r) async {
      final plan = await const CompressionRunner().run(r);
      expect(plan, isA<ReadyToWrite>());
      return plan as ReadyToWrite;
    }

    Uint8List withCom(Uint8List jpeg, int total) {
      final at = 4 + (jpeg[4] << 8 | jpeg[5]);
      final len = total - 2;
      return Uint8List.fromList(
          [...jpeg.sublist(0, at), 0xFF, 0xFE, len >> 8, len & 0xFF, ...List.filled(len - 2, 0x20), ...jpeg.sublist(at)]);
    }

    test('every golden case output passes, also with COM padding of 4 B and 65,537 B', () async {
      var checked = 0, padded = 0, dpi = 0;
      for (final c in goldenCases) {
        final px = NativePixelBuffer.allocate(width: c.width, height: c.height, channels: c.channels, hasTransparency: c.channels == 4);
        px.bytes.setAll(0, c.pixels());
        final plan = await const CompressionRunner()
            .run(CompressionRequest(pixels: px, minKb: c.minKb, maxKb: c.maxKb, format: c.format, dpi: c.dpi));
        if (plan is! ReadyToWrite) continue;
        expect(checkFile(plan.bytes).map(describe), isEmpty, reason: c.name);
        checked++;
        if (plan.paddingBytes > 0) padded++;
        if (c.dpi != null) dpi++;
        if (plan.format == OutputFormat.jpeg) {
          for (final com in [4, 65537]) {
            expect(checkFile(withCom(plan.bytes, com)).map(describe), isEmpty, reason: '${c.name} + COM $com');
          }
        }
      }
      expect(checked, greaterThan(20));
      expect(padded, greaterThan(0), reason: 'a padded case is included');
      expect(dpi, greaterThan(0), reason: 'the dpi300 case is included');
    });

    test('FR-8 JPEG: DPI changes only the JFIF density bytes 13-17, same length', () {
      final px = pixels(320, 240);
      Uint8List enc(int? dpi) => const TurboJpegEncoder().encodeJpeg(px.pointer,
          width: 320, height: 240, quality: 80, subsampling: Subsampling.yuv420, optimiseHuffman: true, dpi: dpi);
      final base = enc(null);
      expect(checkFile(base), isEmpty);
      for (final dpi in [200, 300]) {
        final d = enc(dpi);
        expect(checkFile(d), isEmpty, reason: 'dpi $dpi');
        expect(d.length, base.length);
        final diff = [for (var i = 0; i < d.length; i++) if (d[i] != base[i]) i];
        expect(diff.every((i) => i >= 13 && i <= 17), isTrue, reason: 'changed offsets $diff');
        expect((d[13], d[14] << 8 | d[15], d[16] << 8 | d[17]), (1, dpi, dpi));
      }
    });

    test('FR-8 PNG: DPI adds one 21-byte pHYs after IHDR, rest identical', () {
      final px = pixels(200, 150);
      final base = const DartPngEncoder().encodePng(px);
      expect(checkFile(base), isEmpty);
      for (final dpi in [200, 300]) {
        final d = const DartPngEncoder().encodePng(px, dpi: dpi);
        expect(checkFile(d), isEmpty, reason: 'dpi $dpi');
        expect(d.length, base.length + 21);
        expect(String.fromCharCodes(d.sublist(37, 41)), 'pHYs');
        final data = ByteData.sublistView(d, 41, 50);
        final ppu = (dpi / 0.0254).round();
        expect((data.getUint32(0), data.getUint32(4), data.getUint8(8)), (ppu, ppu, 1));
        expect([...d.sublist(0, 33), ...d.sublist(54)], base);
      }
    });

    test('FR-8 through CompressionRunner with padding: passes, density is the DPI', () async {
      final out = await run(CompressionRequest(pixels: pixels(64, 48), minKb: 30, maxKb: 40, format: OutputFormat.jpeg, dpi: 200));
      expect(out.paddingBytes, greaterThan(0));
      expect(checkFile(out.bytes), isEmpty);
      expect((out.bytes[13], out.bytes[14] << 8 | out.bytes[15]), (1, 200));
      final png = await run(CompressionRequest(pixels: pixels(64, 48), maxKb: 40, format: OutputFormat.png, dpi: 200));
      expect(checkFile(png.bytes), isEmpty);
      expect(String.fromCharCodes(png.bytes.sublist(37, 41)), 'pHYs');
    });

    test('NFR-2: two runs on the same pixels give byte-identical files', () async {
      for (final format in OutputFormat.values) {
        Future<Uint8List> once() async =>
            (await run(CompressionRequest(pixels: pixels(160, 120), maxKb: format == OutputFormat.png ? 200 : 20, format: format))).bytes;
        expect(await once(), await once(), reason: format.name);
      }
    });
  });

  group('T03 seeded fixtures (FR-3 sources, NFR-8)', () {
    const dir = 'test_support/crop_fixtures';
    const jpegIds = ['GPS_AREA', 'GPS_METHOD', 'MAKE', 'MODEL', 'BODY_SERIAL', 'LENS_SERIAL', 'OWNER', 'ARTIST',
        'COPYRIGHT', 'MAKER_NOTE', 'UNIQUE_ID', 'CAPTURE_TIME', 'XMP', 'IPTC', 'THUMB_COM'];
    // Mirrors META_EXPECT in tool/gen_crop_fixtures.py.
    final expected = <String, List<String>>{
      'meta_camera.jpg': jpegIds,
      'meta_trailer.jpg': [...jpegIds, 'TRAILER'],
      'meta_text.png': ['PNG_TEXT', 'PNG_ZTXT', 'PNG_ITXT', 'PNG_EXIF_MAKE', 'CAPTURE_TIME'],
      'meta_camera.heic': jpegIds.where((id) => id != 'IPTC').toList(),
    };

    /// File bytes plus the inflated payload of every zTXt chunk.
    List<int> searchable(String name) {
      final b = File('$dir/$name').readAsBytesSync();
      final out = <int>[...b];
      if (!name.endsWith('.png')) return out;
      for (var pos = 8; pos + 12 <= b.length;) {
        final len = ByteData.sublistView(b, pos, pos + 4).getUint32(0);
        if (String.fromCharCodes(b.sublist(pos + 4, pos + 8)) == 'zTXt') {
          final data = b.sublist(pos + 8, pos + 8 + len);
          out.addAll(zlib.decode(data.sublist(data.indexOf(0) + 2)));
        }
        pos += 12 + len;
      }
      return out;
    }

    test('every canary ID is seeded in at least one fixture', () {
      expect(expected.values.expand((ids) => ids).toSet(), containsAll(canaries.keys));
      expect(canaries.keys, containsAll(expected.values.expand((ids) => ids).toSet()));
    });

    for (final MapEntry(key: name, value: ids) in expected.entries) {
      test('$name exists and carries each of its canaries', () {
        expect(File('$dir/$name').existsSync(), isTrue, reason: 'missing fixture');
        final hits = canaryHits(searchable(name)).map((p) => p.name).toSet();
        expect(hits, containsAll(ids));
      });
    }

    test('manifest SHA-256 matches each meta_* file', () {
      final manifest = File('$dir/MANIFEST.md').readAsStringSync();
      for (final name in expected.keys) {
        final hash = sha256.convert(File('$dir/$name').readAsBytesSync()).toString();
        expect(manifest, contains('| `$name` |'), reason: name);
        expect(manifest, contains('`$hash`'), reason: name);
      }
    });
  });

  test('the checker imports only dart:io and dart:typed_data (NFR-3)', () {
    final src = File('tool/metadata/check_output.dart').readAsLinesSync();
    final imports = src.where((l) => l.startsWith('import ')).toList();
    expect(imports, ["import 'dart:io';", "import 'dart:typed_data';"]);
  });
}
