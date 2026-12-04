import 'package:flutter/foundation.dart' show debugPrint;

import '../domain/compression_result.dart';

/// FEAT-015 outcome codes (PRD section 5, FR-20). Enum only: no size,
/// quality or image data ever goes with them.
enum SuggestionCode {
  formatJpeg('SUG_FORMAT_JPEG'),
  modeFill('SUG_MODE_FILL'),
  tipPhoto('SUG_TIP_PHOTO'),
  noneLeft('SUG_NONE_LEFT'),
  tapped('SUG_TAPPED'),
  probeSkipped('PROBE_SKIPPED'),
  noticeQualityLowered('NOTICE_QUALITY_LOWERED'),
  noticeFormatChanged('NOTICE_FORMAT_CHANGED');

  const SuggestionCode(this.code);
  final String code;
}

/// Where log lines go; replaceable in tests.
typedef LogSink = void Function(String line);

void _debugPrintSink(String line) => debugPrint(line);

/// Outcome logging (NFR-7, PRD section 10). Every input is an enum, so a line
/// can only hold enum names: no paths, file names, sizes or pixel data.
class OutcomeLog {
  const OutcomeLog([this._sink = _debugPrintSink]);

  final LogSink _sink;

  void success(OutputFormat format, Set<Notice> notices) =>
      _sink('exactsize.compression outcome=SUCCESS format=${format.name}${_notices(notices)}');

  void failure(Reason reason, Set<Notice> notices) =>
      _sink('exactsize.compression outcome=${reason.code}${_notices(notices)}');

  /// FEAT-015: one suggestion event, as its code only.
  void suggestion(SuggestionCode code) => _sink('exactsize.suggestion code=${code.code}');

  /// Notices that say something about the image itself stay out of logs
  /// (FEAT-015 FR-20: a quality signal can fingerprint an image; FEAT-008
  /// FR-34: the borders notice would reveal the mode).
  static const _neverLogged = {Notice.qualityLowered, Notice.bordersAdded};

  static String _notices(Set<Notice> notices) {
    final logged = notices.difference(_neverLogged);
    return logged.isEmpty ? '' : ' notices=${(logged.map((n) => n.name).toList()..sort()).join(',')}';
  }
}
