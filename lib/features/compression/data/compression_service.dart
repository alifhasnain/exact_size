import '../domain/compression_request.dart';
import '../domain/compression_result.dart';
import '../domain/jpeg_plan.dart';
import '../domain/suggestions.dart';
import 'compression_runner.dart';
import 'outcome_log.dart';
import 'temp_files.dart';

/// Entry point of FEAT-004 (tech.md section 4): runs the search on the worker
/// isolate, then writes only the final file. Ownership of the request's pixels
/// moves here (ADR-003). A cancel that lands while the file is written still
/// wins: the file is deleted and the result is `CANCELLED`. Every outcome is
/// logged as enum names only (NFR-7).
class CompressionService {
  const CompressionService(this._runner, this._files, [this._log = const OutcomeLog()]);

  final CompressionRunner _runner;
  final TempFiles _files;
  final OutcomeLog _log;

  Future<CompressionResult> compress(
    CompressionRequest request, {
    CancelSignal? cancel,
    void Function(int pass, int maxPasses)? onProgress,
    void Function(CompressionFailure failure)? onFailureEarly,
  }) async {
    final result = await _compress(request, cancel, onProgress, onFailureEarly);
    switch (result) {
      case CompressionSuccess(:final format, :final notices):
        _log.success(format, notices);
      case CompressionFailure(:final reason, :final notices, :final probe):
        _log.failure(reason, notices);
        if (probe == JpegProbe.skipped) _log.suggestion(SuggestionCode.probeSkipped); // FEAT-015 FR-19
    }
    return result;
  }

  Future<CompressionResult> _compress(
    CompressionRequest request,
    CancelSignal? cancel,
    void Function(int pass, int maxPasses)? onProgress,
    void Function(CompressionFailure failure)? onFailureEarly,
  ) async {
    final borders = request.pixels.hasBorders; // FEAT-008: read now, the runner frees the pixels
    // FEAT-015 FR-10 (decision 2026-12-01): failures carry bordersAdded too, so the failure
    // screen can offer Fill. Never shown there and never logged (OutcomeLog filters it).
    CompressionFailure marked(CompressionFailure f) => !borders
        ? f
        : CompressionFailure(
            reason: f.reason,
            closestBytes: f.closestBytes,
            direction: f.direction,
            jpegWouldFit: f.jpegWouldFit,
            probe: f.probe,
            probeFlattened: f.probeFlattened,
            notices: {...f.notices, Notice.bordersAdded},
          );
    final plan = await _runner.run(request,
        cancel: cancel,
        onProgress: onProgress,
        onFailureEarly: onFailureEarly == null ? null : (f) => onFailureEarly(marked(f)));
    switch (plan) {
      case PlanFailed(:final failure):
        return failure.reason == Reason.cancelled ? failure : marked(failure);
      case ReadyToWrite r:
        final String path;
        try {
          path = await _files.write(r.bytes, r.format);
        } on TempWriteException {
          return CompressionFailure(
              reason: Reason.writeFailed, closestBytes: r.bytes.length, notices: r.notices);
        }
        if (cancel?.isCancelled ?? false) {
          await _files.delete(path);
          return const CompressionFailure(reason: Reason.cancelled);
        }
        return CompressionSuccess(
          tempFilePath: path,
          sizeBytes: r.bytes.length,
          format: r.format,
          quality: r.quality,
          subsampling: r.subsampling,
          optimisedHuffman: r.optimisedHuffman,
          paddingBytes: r.paddingBytes,
          notices: {
            ...r.notices,
            if (qualityLowered(r.format, r.quality, r.paddingBytes)) Notice.qualityLowered, // FEAT-015 FR-16
            if (request.formatSwitched) Notice.formatChanged, // FEAT-015 FR-7
            if (borders) Notice.bordersAdded, // FEAT-008 FR-24, in addition to paddingAdded (FR-28)
          },
        );
    }
  }
}
