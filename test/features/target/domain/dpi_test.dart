import 'dart:typed_data';

import 'package:exact_size/features/compression/data/compression_runner.dart';
import 'package:exact_size/features/compression/data/dart_png_encoder.dart';
import 'package:exact_size/features/compression/data/native_pixel_buffer.dart';
import 'package:exact_size/features/compression/data/turbo_jpeg_encoder.dart';
import 'package:exact_size/features/compression/domain/compression_request.dart';
import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/jpeg_plan.dart';
import 'package:exact_size/features/compression/domain/subsampling.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:exact_size/features/target/domain/target_spec.dart';
import 'package:exact_size/features/target/domain/validate_target_input.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../test_support/synthetic_images.dart';
import '../../../../tool/metadata/check_output.dart';

/// FEAT-010-T01: the optional DPI on the target (FR-1 to FR-6, FR-11, FR-13, NFR-1, NFR-5).
const _base = TargetInput(width: '300', height: '400', maxKb: '50');

TargetInputResult _v(String dpi) => validateTargetInput(_base.copyWith(dpi: dpi));

/// PNG `pHYs` pixels per metre read back as DPI, the way a reader converts it.
int _pngDpi(Uint8List png) {
  expect(String.fromCharCodes(png.sublist(37, 41)), 'pHYs');
  final d = ByteData.sublistView(png, 41, 50);
  expect(d.getUint32(0), d.getUint32(4));
  expect(d.getUint8(8), 1, reason: 'unit is the metre');
  return (d.getUint32(0) * 0.0254).round();
}

void main() {
  group('validation (FR-1, FR-2)', () {
    test('empty is no DPI and no error', () {
      final r = _v('');
      expect(r, isA<TargetInputValid>());
      expect((r as TargetInputValid).spec.dpi, isNull);
    });

    test('1 and 1200 are accepted, digits are read like the KB fields', () {
      for (final (text, value) in [('1', 1), ('1200', 1200), ('300', 300), (' 300 ', 300), ('٣٠٠', 300), ('0300', 300)]) {
        final r = _v(text);
        expect(r, isA<TargetInputValid>(), reason: text);
        expect((r as TargetInputValid).spec.dpi, value, reason: text);
      }
    });

    test('out of range: 0, 1201, a 20-digit paste, a sign or letters', () {
      for (final text in ['0', '1201', '12345678901234567890', '-5', 'abc']) {
        final r = _v(text);
        expect(r, isA<TargetInputInvalid>(), reason: text);
        expect((r as TargetInputInvalid).errors[TargetField.dpi], const DpiError(DpiMessage.outOfRange), reason: text);
      }
    });

    test('not whole: any separator', () {
      for (final text in ['300.5', '300,5', '1,000', '1.000', '٣٠٠٫٥']) {
        final r = _v(text);
        expect(r, isA<TargetInputInvalid>(), reason: text);
        expect((r as TargetInputInvalid).errors[TargetField.dpi], const DpiError(DpiMessage.notWhole), reason: text);
      }
    });

    test('a DPI error comes after the other fields and never hides them', () {
      final r = validateTargetInput(const TargetInput(width: '', height: '400', maxKb: '50', dpi: '0')) as TargetInputInvalid;
      expect(r.errors.keys, containsAll([TargetField.width, TargetField.dpi]));
      expect(r.firstField, TargetField.width);
      expect((_v('0') as TargetInputInvalid).firstField, TargetField.dpi);
    });

    test('text, withText and equality include the DPI', () {
      final i = _base.withText(TargetField.dpi, '200');
      expect(i.text(TargetField.dpi), '200');
      expect(i, isNot(_base));
      expect(i, _base.copyWith(dpi: '200'));
      expect(i.hashCode, _base.copyWith(dpi: '200').hashCode);
    });
  });

  group('the spec carries the DPI to compression (FR-3, FR-5, FR-11)', () {
    final px = NativePixelBuffer.allocate(width: 1, height: 1, channels: 3, hasTransparency: false);
    tearDownAll(px.free);

    test('request passes it, also for a switched run; empty passes null', () {
      const spec = TargetSpec(width: 300, height: 400, maxKb: 50, format: OutputFormat.png, dpi: 200);
      expect(spec.request(px).dpi, 200);
      expect(spec.request(px, format: OutputFormat.jpeg, formatSwitched: true).dpi, 200);
      expect(spec.withFormat(OutputFormat.jpeg).dpi, 200);
      expect(spec.withFormat(OutputFormat.jpeg).request(px).dpi, 200);
      expect((_v('') as TargetInputValid).spec.request(px).dpi, isNull);
    });

    test('equality includes it; toString never shows it', () {
      const a = TargetSpec(width: 300, height: 400, maxKb: 50, format: OutputFormat.jpeg, dpi: 300);
      expect(a, isNot(const TargetSpec(width: 300, height: 400, maxKb: 50, format: OutputFormat.jpeg)));
      expect('$a ${_base.copyWith(dpi: '300')} ${const DpiError(DpiMessage.outOfRange)}', isNot(contains('300')));
    });

    test('the range constants are 1 and 1200', () => expect((minDpi, maxDpi), (1, 1200)));
  });

  group('the file carries the label (FR-4, FR-6, FR-13, NFR-1, NFR-5)', () {
    NativePixelBuffer pixels(int w, int h, {int seed = 1}) {
      final px = NativePixelBuffer.allocate(width: w, height: h, channels: 3, hasTransparency: false);
      px.bytes.setAll(0, syntheticPhoto(w, h, channels: 3, seed: seed));
      addTearDown(px.free);
      return px;
    }

    test('PNG: every DPI from 1 to 1200 reads back as itself', () {
      // image 4.13.1 stores round(dpi × 39.3701) pixels per metre (png_info.dart).
      for (var dpi = minDpi; dpi <= maxDpi; dpi++) {
        expect(((dpi * 39.3701).round() * 0.0254).round(), dpi, reason: '$dpi');
      }
      final px = pixels(40, 30);
      for (final dpi in [1, 300, 1200]) {
        expect(_pngDpi(const DartPngEncoder().encodePng(px, dpi: dpi)), dpi);
      }
    });

    test('JPEG: units 1 and X = Y = DPI at 1, 300 and 1200', () {
      final px = pixels(64, 48);
      for (final dpi in [1, 300, 1200]) {
        final j = const TurboJpegEncoder().encodeJpeg(px.pointer,
            width: 64, height: 48, quality: 80, subsampling: Subsampling.yuv420, optimiseHuffman: true, dpi: dpi);
        expect(checkFile(j), isEmpty);
        expect((j[13], j[14] << 8 | j[15], j[16] << 8 | j[17]), (1, dpi, dpi));
      }
    });

    test('JPEG through the runner: same length, quality and subsampling with or without DPI; deterministic', () async {
      Future<ReadyToWrite> once(int? dpi) async =>
          (await const CompressionRunner().run(
              CompressionRequest(pixels: pixels(200, 150), maxKb: 8, format: OutputFormat.jpeg, dpi: dpi))) as ReadyToWrite;
      final plain = await once(null);
      final dpi = await once(300);
      expect(dpi.bytes.length, plain.bytes.length);
      expect((dpi.quality, dpi.subsampling, dpi.paddingBytes), (plain.quality, plain.subsampling, plain.paddingBytes));
      expect((await once(300)).bytes, dpi.bytes);
    });

    test('PNG 21 bytes over the ceiling: the run fails instead of dropping the DPI', () async {
      // A picture whose plain PNG sits within 20 bytes under a whole KB ceiling.
      for (var w = 24; w < 400; w++) {
        final px = pixels(w, 24, seed: w);
        final size = const DartPngEncoder().encodePng(px).length;
        final maxKb = (size + 999) ~/ 1000;
        if (maxKb * 1000 - size > 20) continue;
        Future<Object> run(int? dpi) async => await const CompressionRunner()
            .run(CompressionRequest(pixels: px, maxKb: maxKb, format: OutputFormat.png, dpi: dpi, probe: false));
        expect(await run(null), isA<ReadyToWrite>());
        final withDpi = await run(300);
        expect(withDpi, isA<PlanFailed>());
        expect((withDpi as PlanFailed).failure.reason, isNot(Reason.cancelled));
        return;
      }
      fail('no picture landed within 20 bytes of a KB ceiling');
    });
  });
}
