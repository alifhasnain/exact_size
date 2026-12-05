import '../../compression/domain/compression_request.dart';
import '../../compression/domain/compression_result.dart';
import '../../compression/domain/pixel_buffer.dart';
import '../../crop/domain/crop_types.dart';

/// FEAT-010 FR-2: DPI range (the preset library rules use the same).
const minDpi = 1, maxDpi = 1200;

/// A validated target (FEAT-005 tech section 4): output size for crop
/// (FEAT-002) and the KB range and format for compression (FEAT-004).
/// Only `validateTargetInput` builds one from user text.
final class TargetSpec {
  const TargetSpec(
      {required this.width, required this.height, this.minKb, required this.maxKb, required this.format, this.dpi});

  final int width;
  final int height;
  final int? minKb;
  final int maxKb;
  final OutputFormat format;

  /// FEAT-010: written into the file as a label; null writes none (FR-3).
  final int? dpi;

  /// FEAT-002 output size.
  Target get dimensions => Target(width, height);

  /// FEAT-004 job; ownership of [pixels] moves with the request (ADR-003).
  /// FEAT-015: [format] overrides this run only ([formatSwitched]); [probe]
  /// is false when the JPEG option was already tried.
  CompressionRequest request(PixelBuffer pixels,
          {OutputFormat? format, bool formatSwitched = false, bool probe = true}) =>
      CompressionRequest(
          pixels: pixels,
          minKb: minKb,
          maxKb: maxKb,
          format: format ?? this.format,
          dpi: dpi,
          formatSwitched: formatSwitched,
          probe: probe);

  /// A copy with another format, for the spec check of a switched run
  /// (FEAT-015 FR-7). The typed spec is never replaced.
  TargetSpec withFormat(OutputFormat f) =>
      TargetSpec(width: width, height: height, minKb: minKb, maxKb: maxKb, format: f, dpi: dpi);

  @override
  bool operator ==(Object other) =>
      other is TargetSpec &&
      other.width == width &&
      other.height == height &&
      other.minKb == minKb &&
      other.maxKb == maxKb &&
      other.format == format &&
      other.dpi == dpi;

  @override
  int get hashCode => Object.hash(width, height, minKb, maxKb, format, dpi);

  /// The user's numbers stay out of logs and crash reports (FR-14).
  @override
  String toString() => 'TargetSpec(<redacted>)';
}
