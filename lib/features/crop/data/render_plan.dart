import 'dart:ffi';

import 'package:es_codec/es_codec.dart';

import '../../compression/domain/pixel_buffer.dart';
import '../domain/crop_math.dart';
import '../domain/crop_types.dart';
import '../domain/fit_math.dart';
import '../domain/orientation.dart';

/// Geometry of one render, FEAT-002-TECH steps 2–3 plus the FEAT-008 Fit
/// branch (FEAT-008-TECH section 3). Pure, so the host tests run the same
/// numbers the worker uses. Never logged (FEAT-008 FR-34).
final class RenderPlan {
  const RenderPlan._(this.d4, this.raw, this.rw, this.rh, this.sample, this.fit, this.content);

  /// One transform for EXIF and manual turns.
  final Orientation d4;

  /// Source region to decode, in raw space.
  final CropRect raw;

  /// Output size before orienting (raw axes).
  final int rw, rh;

  /// Decode sample size (FEAT-002 FR-7; in Fit on fw×fh, FEAT-008 FR-10).
  final int sample;

  /// Fit layout in output space; null in Fill.
  final FitLayout? fit;

  /// Where the one resample writes, in raw output axes: the whole rw×rh in
  /// Fill, the content rect in Fit.
  final CropRect content;

  /// Null when [mode] is Fit and [rect] is not the whole oriented image
  /// (FEAT-008 tech section 3 step 1: `INTERNAL_ERROR`).
  static RenderPlan? of(SourceInfo info, CropRect rect, int turns, Target target, FitMode mode) {
    final d4 = Orientation.fromExif(info.exifOrientation).then(Orientation.rotation(turns));
    final raw = d4.mapRectToRaw(rect, info.rawWidth, info.rawHeight);
    final (rw, rh) = d4.quarterTurns.isOdd ? (target.height, target.width) : (target.width, target.height);
    if (mode == FitMode.fill) {
      return RenderPlan._(d4, raw, rw, rh, CropMath.sampleSize(rect, target), null, CropRect(0, 0, rw, rh));
    }
    final (sw, sh) = d4.orientedSize(info.rawWidth, info.rawHeight);
    if (rect != CropRect(0, 0, sw, sh)) return null;
    final l = FitMath.layout(sw, sh, target);
    return RenderPlan._(d4, raw, rw, rh, CropMath.sampleSize(rect, Target(l.w, l.h)), l,
        d4.mapRectToRaw(CropRect(l.x, l.y, l.w, l.h), rw, rh));
  }

  /// Debug-only count of [composeInto] resample calls in this isolate (FEAT-008 FR-10).
  static int debugResampleCalls = 0;

  /// Step 6: the one resample from decoded pixels ([w]×[h] at [stride] bytes
  /// per row) into [out] (rw×rh×4). Fill writes the whole tight buffer as
  /// before (no `outStride`). Fit with borders prefills 255 first, then writes
  /// only the content rect at stride rw·4, so the borders stay opaque white
  /// (FEAT-008 FR-9, FR-15). Shortcut: the prefill runs in Dart; if it takes
  /// over 100 ms at 24 MP, move it to a memset in es_codec.
  void composeInto(Pointer<Uint8> src, int w, int h, int stride, Pointer<Uint8> out, {required bool alpha}) {
    if (fit?.hasBorders ?? false) out.asTypedList(rw * rh * 4).fillRange(0, rw * rh * 4, 255);
    assert(() {
      debugResampleCalls++;
      return true;
    }());
    resample(src, w, h, stride, out + (content.y * rw + content.x) * 4, content.w, content.h,
        alpha: alpha, outStride: fit == null ? null : rw * 4);
  }

  @override
  String toString() => 'RenderPlan(redacted)';
}
