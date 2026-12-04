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

/// What a failure screen item offers (PRD section 5 catalog). There is no
/// Fill → Fit, JPEG → PNG or computed-size kind (FR-11, FR-25).
enum SuggestionKind { formatJpeg, modeFill, tipPhoto }

/// One conditional item. The caveat flags carry no number (FR-8, FR-9).
final class SuggestionItem {
  const SuggestionItem(this.kind, {this.transparencyLost = false, this.lowerQuality = false});
  final SuggestionKind kind;

  /// JPEG item only: transparent areas become white (FR-8).
  final bool transparencyLost;

  /// JPEG item only: the probe fitted in the soft band (FR-9).
  final bool lowerQuality;

  @override
  bool operator ==(Object other) =>
      other is SuggestionItem &&
      other.kind == kind &&
      other.transparencyLost == transparencyLost &&
      other.lowerQuality == lowerQuality;

  @override
  int get hashCode => Object.hash(kind, transparencyLost, lowerQuality);
}

/// A (format, fit) combination already run for this photo and spec (FR-15).
typedef Tried = ({OutputFormat format, bool fit});

/// Everything [suggest] looks at. In memory only; never logged.
final class SuggestionInput {
  const SuggestionInput({
    required this.reason,
    required this.runFormat,
    this.fit = false,
    this.fitWithBorders = false,
    this.probe = JpegProbe.notRun,
    this.probeFlattened = false,
    this.tried = const {},
    this.switches = 0,
  });

  final Reason reason;

  /// Format of the run that failed (a switched run is JPEG).
  final OutputFormat runFormat;

  /// The run used FEAT-008 Fit.
  final bool fit;

  /// Fit added borders (the failure carries `Notice.bordersAdded`; T21).
  final bool fitWithBorders;
  final JpegProbe probe;
  final bool probeFlattened;
  final Set<Tried> tried;

  /// Suggestion switches already taken in this chain.
  final int switches;
}

final class SuggestionSet {
  const SuggestionSet(this.items, {this.noneLeft = false});
  final List<SuggestionItem> items;

  /// "We've tried the options we can" (FR-15).
  final bool noneLeft;
}

const _sizeReasons = {
  Reason.tooDegraded,
  Reason.aboveMax,
  Reason.noFit,
  Reason.belowMin,
  Reason.pngAboveMax,
  Reason.pngBelowMin,
};

/// FR-4: conditional items for a size failure, in catalog order, at most
/// [maxItems]. Pure. Non-size reasons get none (FR-1).
SuggestionSet suggest(SuggestionInput i) {
  if (!_sizeReasons.contains(i.reason)) return const SuggestionSet([]);
  final canSwitch = i.switches < maxSwitches;
  final pngFailure = i.reason == Reason.pngAboveMax || i.reason == Reason.pngBelowMin;
  final tooSmall = i.reason == Reason.pngBelowMin || i.reason == Reason.belowMin;
  final items = <SuggestionItem>[
    if (canSwitch &&
        pngFailure &&
        i.runFormat == OutputFormat.png &&
        (i.probe == JpegProbe.fits || i.probe == JpegProbe.fitsLowQuality) &&
        !i.tried.contains((format: OutputFormat.jpeg, fit: i.fit)))
      SuggestionItem(SuggestionKind.formatJpeg,
          transparencyLost: i.probeFlattened, lowerQuality: i.probe == JpegProbe.fitsLowQuality),
    if (canSwitch && tooSmall && i.fit && i.fitWithBorders && !i.tried.contains((format: i.runFormat, fit: false)))
      const SuggestionItem(SuggestionKind.modeFill),
    if (i.reason == Reason.tooDegraded || i.reason == Reason.aboveMax || i.reason == Reason.pngAboveMax)
      const SuggestionItem(SuggestionKind.tipPhoto),
  ];
  final shown = items.take(maxItems).toList();
  return SuggestionSet(shown, noneLeft: i.switches > 0 && shown.isEmpty);
}
