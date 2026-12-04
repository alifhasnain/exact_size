import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/compression_result.dart';
import '../domain/suggestions.dart';
import '../domain/target_validator.dart';

/// Text for a failure: the message, plus an optional hint line (FR-10, PRD
/// section 9). Kept apart so no message is joined by concatenation (NFR-4).
final class FailureText {
  const FailureText(this.message, [this.hint]);
  final String message;
  final String? hint;
}

/// Maps FEAT-004 outcomes to localised text (FR-11, NFR-4; tech.md).
///
/// Every number and "KB" goes through [AppLocalizations] and is wrapped in
/// Unicode first-strong isolates (U+2068 … U+2069), so sizes stay readable in
/// Arabic. Achieved sizes are rounded away from the target, so the shown
/// value is never inside the range when the file is not (see [achievedKb]).
class OutcomeMessages {
  OutcomeMessages(this._l10n) : _number = NumberFormat.decimalPattern(_l10n.localeName);

  final AppLocalizations _l10n;
  final NumberFormat _number;

  /// [minKb] and [maxKb] are the target the user asked for.
  FailureText failure(CompressionFailure f, {required int? minKb, required int maxKb}) {
    final l = _l10n;
    return switch (f.reason) {
      Reason.tooDegraded => FailureText(_tooDegraded(f, minKb: minKb, maxKb: maxKb)),
      Reason.noFit when f.closestBytes != null =>
        FailureText(l.outcomeNoFitNarrow(_kb(achievedKb(f.closestBytes!, f.direction)))),
      Reason.aboveMax ||
      Reason.noFit ||
      Reason.belowMin ||
      Reason.pngAboveMax ||
      Reason.pngBelowMin =>
        FailureText(
          _cantReach(f, minKb: minKb, maxKb: maxKb),
          switch (f.reason) {
            Reason.pngAboveMax when f.jpegWouldFit => l.outcomeHintJpegWouldFit,
            Reason.pngBelowMin => l.outcomeHintTryJpeg,
            _ => null,
          },
        ),
      // INVALID_TARGET is shown from TargetMessage (see [target]); this is
      // only reached if a caller has no message to show.
      Reason.invalidTarget => FailureText(l.targetInvalidNumber),
      Reason.unsupportedInput => FailureText(l.outcomeUnsupportedInput),
      Reason.imageTooLarge => FailureText(l.outcomeImageTooLarge),
      Reason.outOfMemoryHandled => FailureText(l.outcomeOutOfMemory),
      Reason.writeFailed => FailureText(l.outcomeWriteFailed),
      Reason.cancelled => FailureText(l.outcomeCancelled),
    };
  }

  String notice(Notice n) => switch (n) {
        Notice.narrowRange => _l10n.noticeNarrowRange,
        Notice.paddingAdded => _l10n.noticePaddingAdded,
        Notice.transparencyFlattened => _l10n.noticeTransparencyFlattened,
        Notice.qualityLowered => _l10n.noticeQualityLowered,
        Notice.formatChanged => _l10n.noticeFormatChanged,
        Notice.bordersAdded => _l10n.noticeFitBorders,
      };

  /// PRD section 8 validation messages (FR-16).
  String target(TargetMessage m) => switch (m) {
        TargetMessage.maxOutOfRange =>
          _l10n.targetMaxOutOfRange(_iso(_number.format(minMaxKb)), _kb(maxKbLimit)),
        TargetMessage.minNotBelowMax => _l10n.targetMinNotBelowMax,
        TargetMessage.wholeNumbersOnly => _l10n.targetWholeNumbersOnly,
        TargetMessage.invalidNumber => _l10n.targetInvalidNumber,
        TargetMessage.chooseJpegOrPng => _l10n.targetChooseJpegOrPng,
      };

  /// Screen-reader progress text for pass [pass] of [total] (NFR-5).
  String progress(int pass, int total) =>
      _l10n.announceProgress(_iso(_number.format(pass)), _iso(_number.format(total)));

  /// Screen-reader text for a file inside the window (NFR-5). Rounded to the
  /// nearest 0.1 KB of 1000 bytes, which always stays within min–max (FR-3).
  String success(CompressionSuccess s) => _l10n.announceSuccess(_kb(achievedKb(s.sizeBytes, null)));

  /// Pixels did not match the target (PRD section 8; a programming error).
  String get internalError => _l10n.outcomeInternalError;

  String _cantReach(CompressionFailure f, {required int? minKb, required int maxKb}) {
    final closest = f.closestBytes;
    // FEAT-015 AC-1.5: an unknown size is left out, never shown as "0 KB".
    if (closest == null) {
      return minKb == null
          ? _l10n.outcomeCantReachMaxNoSize(_kb(maxKb))
          : _l10n.outcomeCantReachRangeNoSize(_range(minKb, maxKb));
    }
    final achieved = _kb(achievedKb(closest, f.direction));
    return minKb == null
        ? _l10n.outcomeCantReachMax(_kb(maxKb), achieved)
        : _l10n.outcomeCantReachRange(_range(minKb, maxKb), achieved);
  }

  /// FEAT-015 FR-3: the app chose not to make the file. The smallest size is
  /// the file at the quality floor (gate G-C held), rounded away from the target.
  String _tooDegraded(CompressionFailure f, {required int? minKb, required int maxKb}) {
    final target = minKb == null ? _kb(maxKb) : _range(minKb, maxKb);
    final closest = f.closestBytes;
    return closest == null
        ? _l10n.outcomeTooDegraded(target)
        : _l10n.outcomeTooDegradedWithSize(target, _kb(achievedKb(closest, Direction.tooBig)));
  }

  String _range(int minKb, int maxKb) => _iso(_l10n.kbRange(_number.format(minKb), _number.format(maxKb)));

  /// FEAT-015 FR-6 to FR-10, FR-14: the button or tip text of an item, then
  /// its caveat lines (no numbers).
  ({String label, List<String> caveats}) suggestion(SuggestionItem item) => switch (item.kind) {
        SuggestionKind.formatJpeg => (
            label: _l10n.suggestJpeg,
            caveats: [
              _l10n.suggestJpegCaveat,
              if (item.transparencyLost) _l10n.suggestJpegTransparent,
              if (item.lowerQuality) _l10n.suggestJpegLowerQuality,
            ]
          ),
        SuggestionKind.modeFill => (label: _l10n.suggestFill, caveats: [_l10n.suggestFillCaveat]),
        SuggestionKind.tipPhoto => (label: _l10n.suggestTipPhoto, caveats: const []),
      };

  /// FEAT-015 FR-13: what a picture-size change would do, as information only.
  String? editTargetInfo(Direction? direction) => switch (direction) {
        Direction.tooBig => _l10n.editTargetSmaller,
        Direction.tooSmall => _l10n.editTargetLarger,
        null => null,
      };

  String get checkingOptions => _l10n.suggestChecking;
  String get noneLeft => _l10n.suggestNoneLeft;
  String get editTarget => _l10n.actionEditTarget;
  String suggestionsReady(int count) => _l10n.suggestReady(_iso(_number.format(count)));

  String _kb(num value) => _iso(_l10n.kbAmount(_number.format(value)));

  static String _iso(String s) => '\u2068$s\u2069';
}

/// Closest size in KB with one decimal, rounded away from the target window
/// (FR-3: floor min×1024, ceiling max×1000) [Assumption, to confirm with the
/// Product Owner]: too big counts 1000 bytes per KB and rounds up, too small
/// counts 1024 and rounds down. So 50,001 B is "50.1 KB" against a 50 KB max,
/// and 20,000 B is "19.5 KB" against a 20 KB min, never a value in range.
double achievedKb(int bytes, Direction? direction) => switch (direction) {
      Direction.tooSmall => (bytes * 10 ~/ 1024) / 10,
      Direction.tooBig => ((bytes * 10 + 999) ~/ 1000) / 10,
      null => (bytes * 10 / 1000).round() / 10,
    };
