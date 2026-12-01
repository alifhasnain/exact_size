import 'compression_result.dart';
import 'size_search.dart';

/// FEAT-015 tuning values, in one place (NFR-9).

/// JPEG successes below this quality get the "quality lowered" notice
/// (FR-16). [Assumption] 60, tuned with the floor in T11.
const qWarn = 60;

/// Longest a phase-2 JPEG probe may run before it counts as skipped (FR-19).
/// [Assumption] the FEAT-004 NFR-1 p95.
const probeTimeBox = Duration(seconds: 8);

/// At most this many suggestion switches in a chain (FR-15).
const maxSwitches = 2;

/// At most this many conditional items on the failure screen (FR-2).
const maxItems = 2;

/// FR-16: a JPEG success made at a quality in [qFloor, qWarn), not raised by
/// padding. Successes never go below [qFloor] (FR-17), so `< qWarn` is the band.
bool qualityLowered(OutputFormat format, int? quality, int paddingBytes) =>
    format == OutputFormat.jpeg && paddingBytes == 0 && quality != null && quality >= qFloor && quality < qWarn;
