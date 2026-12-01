import 'compression_result.dart';
import 'pixel_buffer.dart';

/// One compression job (tech.md section 4). Ownership of [pixels] moves to
/// FEAT-004 with the request (ADR-003).
final class CompressionRequest {
  const CompressionRequest({
    required this.pixels,
    required this.maxKb,
    required this.format,
    this.minKb,
    this.dpi,
    this.formatSwitched = false,
    this.probe = true,
  });

  final PixelBuffer pixels;
  final int? minKb;
  final int maxKb;
  final OutputFormat format;

  /// From FEAT-010; written into JFIF APP0 or PNG pHYs on every pass.
  final int? dpi;

  /// Set only by the FEAT-015 JPEG switch: the format is overridden for this
  /// run, the typed target is unchanged (FR-6, FR-7).
  final bool formatSwitched;

  /// Whether a PNG size failure may run the JPEG probe. False for a switched
  /// run or when (jpeg, mode) was already tried (FEAT-015-TECH section 4).
  final bool probe;
}
