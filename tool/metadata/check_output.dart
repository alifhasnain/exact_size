// FEAT-018 FR-1 to FR-4, FR-12: checks one exported JPEG or PNG against the metadata
// allow-list. Prints only pass or fail, marker or chunk names, IDs and offsets: never the
// path, a segment payload, a text value or a canary token.
//
//   dart run tool/metadata/check_output.dart <file>
//
// Exit 0 "PASS JPEG|PNG"; exit 1 one "FAIL FR-n <NAME> at offset <N>" line per problem;
// exit 2 "FAIL unreadable" (empty, unknown format, truncated, missing file; NFR-8).
// Pure Dart (dart:io, dart:typed_data only) so it runs offline with no Flutter (NFR-3).
import 'dart:io';
import 'dart:typed_data';

/// [rule] is FR-1, FR-2, FR-3 or NFR-8. [name] is the JPEG marker byte in hex, the PNG
/// chunk type, a signature or canary ID, or a parse error code. FR-4 (no colour profile)
/// is enforced by FR-1 (APP2 fails) and FR-2 (iCCP, sRGB, gAMA, cHRM, cICP fail).
typedef Problem = ({String rule, String name, int offset});

/// FR-3 signatures, ID to ASCII text.
const signatures = <String, String>{
  'EXIF': 'Exif',
  'XMP': 'http://ns.adobe.com/',
  'PHOTOSHOP': 'Photoshop 3.0',
  '8BIM': '8BIM',
  'ICC_PROFILE': 'ICC_PROFILE',
  'MPF': 'MPF',
};

/// FR-3 canaries, ID to token, one per seeded metadata field (tech section 5). The
/// fixture generator writes the same tokens; the host test keeps both lists equal.
const canaries = <String, String>{
  'GPS_AREA': '[CANARY-GPS-AREA]',
  'GPS_METHOD': '[CANARY-GPS-METHOD]',
  'MAKE': '[CANARY-MAKE]',
  'MODEL': '[CANARY-MODEL]',
  'BODY_SERIAL': '[CANARY-BODY-SERIAL]',
  'LENS_SERIAL': '[CANARY-LENS-SERIAL]',
  'OWNER': '[CANARY-OWNER]',
  'ARTIST': '[CANARY-ARTIST]',
  'COPYRIGHT': '[CANARY-COPYRIGHT]',
  'MAKER_NOTE': '[CANARY-MAKER-NOTE]',
  'UNIQUE_ID': '[CANARY-UNIQUE-ID]',
  'CAPTURE_TIME': '1901:02:03 04:05:06',
  'XMP': '[CANARY-XMP]',
  'IPTC': '[CANARY-IPTC]',
  'THUMB_COM': '[CANARY-THUMB-COM]',
  'TRAILER': '[CANARY-TRAILER]',
  'PNG_TEXT': '[CANARY-PNG-TEXT]',
  'PNG_ZTXT': '[CANARY-PNG-ZTXT]',
  'PNG_ITXT': '[CANARY-PNG-ITXT]',
  'PNG_EXIF_MAKE': '[CANARY-PNG-EXIF-MAKE]',
};

const _jpegMagic = [0xFF, 0xD8, 0xFF];
const _pngMagic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
const _jfif = [0x4A, 0x46, 0x49, 0x46, 0x00]; // "JFIF" NUL

Problem _p(String rule, String name, int offset) => (rule: rule, name: name, offset: offset);

String _hex(int b) => b.toRadixString(16).toUpperCase().padLeft(2, '0');

bool _startsWith(List<int> b, List<int> prefix, [int at = 0]) {
  if (b.length < at + prefix.length) return false;
  for (var i = 0; i < prefix.length; i++) {
    if (b[at + i] != prefix[i]) return false;
  }
  return true;
}

int _indexOf(List<int> b, List<int> needle, int start, int end) {
  for (var i = start; i + needle.length <= end; i++) {
    if (_startsWith(b, needle, i)) return i;
  }
  return -1;
}

int _u16(List<int> b, int at) => (b[at] << 8) | b[at + 1];

int _u32(List<int> b, int at) => (b[at] << 24) | (b[at + 1] << 16) | (b[at + 2] << 8) | b[at + 3];

/// First hit of each signature inside the given [ranges] (start inclusive, end exclusive).
List<Problem> _signaturesIn(List<int> b, List<(int, int)> ranges) => [
  for (final e in signatures.entries)
    if (ranges.map((r) => _indexOf(b, e.value.codeUnits, r.$1, r.$2)).where((i) => i >= 0)
        case final hits when hits.isNotEmpty)
      _p('FR-3', e.key, hits.first),
];

/// FR-1 (JPEG allow-list) and the FR-3 signature scan of the bytes before SOS.
List<Problem> checkJpeg(Uint8List b) => _jpeg(b).problems;

/// FR-2 (PNG allow-list) and the FR-3 signature scan of every chunk except IDAT.
List<Problem> checkPng(Uint8List b) => _png(b).problems;

/// FR-3 signatures only: JPEG bytes before SOS, PNG chunks other than IDAT.
List<Problem> signatureHits(Uint8List b) => _startsWith(b, _pngMagic)
    ? _signaturesIn(b, _png(b).scanRanges)
    : _signaturesIn(b, _jpeg(b).scanRanges);

/// FR-1 to FR-4 by magic bytes. Empty, unknown or truncated input gives a Problem (NFR-8).
List<Problem> checkFile(Uint8List b) {
  if (b.isEmpty) return [_p('NFR-8', 'EMPTY', 0)];
  if (_startsWith(b, _jpegMagic)) return checkJpeg(b);
  if (_startsWith(b, _pngMagic)) return checkPng(b);
  return [_p('NFR-8', 'UNKNOWN_FORMAT', 0)];
}

/// FR-3 canaries anywhere in [bytes] (a file, or logcat text): first offset per ID.
List<Problem> canaryHits(List<int> bytes) => [
  for (final e in canaries.entries)
    if (_indexOf(bytes, e.value.codeUnits, 0, bytes.length) case final i when i >= 0)
      _p('FR-3', e.key, i),
];

/// The PRD section 8 test message for [p]. Holds no payload or token.
String describe(Problem p) => switch (p.rule) {
  'FR-1' => 'Unexpected JPEG marker 0x${p.name} at offset ${p.offset}. See FEAT-018 FR-1.',
  'FR-2' => 'Unexpected PNG chunk ${p.name} at offset ${p.offset}. See FEAT-018 FR-2.',
  'FR-3' => 'Metadata signature or canary ${p.name} found. See FEAT-018 FR-3.',
  _ => 'File could not be read (${p.name}) at offset ${p.offset}. See FEAT-018 NFR-8.',
};

typedef _Result = ({List<Problem> problems, List<(int, int)> scanRanges});

_Result _jpeg(Uint8List b) {
  final problems = <Problem>[];
  // Signature scan ranges: every pre-SOS segment except the numeric DQT and DHT tables,
  // which, like compressed pixels, could match a short signature by chance.
  final ranges = <(int, int)>[];
  _Result done() => (problems: [...problems, ..._signaturesIn(b, ranges)], scanRanges: ranges);
  _Result fail(String code, int at) {
    problems.add(_p('NFR-8', code, at));
    return done();
  }

  if (!_startsWith(b, _jpegMagic)) return fail('NOT_JPEG', 0);
  var pos = 2;
  var sof0 = 0;
  var first = true;
  while (true) {
    if (pos + 4 > b.length || b[pos] != 0xFF) return fail('TRUNCATED', pos);
    final m = b[pos + 1];
    if (m == 0xFF) {
      pos++; // fill byte
      continue;
    }
    if (m == 0xD8 || m == 0xD9 || m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
      problems.add(_p('FR-1', _hex(m), pos)); // standalone marker before the scan
      if (m == 0xD9) return done();
      pos += 2;
      continue;
    }
    final len = _u16(b, pos + 2);
    final end = pos + 2 + len;
    if (len < 2 || end > b.length) return fail('TRUNCATED', pos);
    if (m != 0xDB && m != 0xC4) ranges.add((pos, end));
    if (m == 0xE0) {
      // Exactly one APP0, first, length 16, no thumbnail, valid density.
      if (!first || !_validApp0(b, pos, len)) problems.add(_p('FR-1', 'E0', pos));
      first = false;
      pos = end;
      continue;
    }
    if (first) problems.add(_p('FR-1', 'E0', pos)); // APP0 missing
    first = false;
    switch (m) {
      case 0xFE:
        for (var i = pos + 4; i < end; i++) {
          if (b[i] != 0x20) {
            problems.add(_p('FR-1', 'FE', pos));
            break;
          }
        }
      case 0xDB || 0xC4:
        break;
      case 0xC0:
        if (++sof0 > 1) problems.add(_p('FR-1', 'C0', pos));
      case 0xDA:
        if (sof0 == 0) problems.add(_p('FR-1', 'DA', pos));
        return _scan(b, end, problems, ranges);
      default:
        problems.add(_p('FR-1', _hex(m), pos));
    }
    pos = end;
  }
}

bool _validApp0(Uint8List b, int pos, int len) {
  if (len != 16 || !_startsWith(b, _jfif, pos + 4)) return false;
  final units = b[pos + 11], x = _u16(b, pos + 12), y = _u16(b, pos + 14);
  final thumb = b[pos + 16] == 0 && b[pos + 17] == 0;
  final density = (units == 0 && x == 1 && y == 1) || (units == 1 && x == y && x >= 1);
  return thumb && density;
}

/// Entropy-coded data after SOS: only stuffed FF 00 and fill bytes, then EOI as the
/// last two bytes. RST markers, a second scan or bytes after EOI fail.
_Result _scan(Uint8List b, int start, List<Problem> problems, List<(int, int)> ranges) {
  final all = [...problems, ..._signaturesIn(b, ranges)];
  for (var i = start; i + 1 < b.length; i++) {
    if (b[i] != 0xFF) continue;
    final m = b[i + 1];
    if (m == 0x00 || m == 0xFF) continue;
    if (m == 0xD9) {
      if (i + 2 != b.length) all.add(_p('FR-1', 'D9', i)); // bytes after EOI
      return (problems: all, scanRanges: ranges);
    }
    all.add(_p('FR-1', _hex(m), i));
    i++;
  }
  all.add(_p('NFR-8', 'TRUNCATED', b.length));
  return (problems: all, scanRanges: ranges);
}

String _chunkName(Uint8List b, int at) {
  final t = b.sublist(at, at + 4);
  final letters = t.every((c) => (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A));
  return letters ? String.fromCharCodes(t) : t.map(_hex).join();
}

_Result _png(Uint8List b) {
  final problems = <Problem>[];
  final ranges = <(int, int)>[];
  _Result done() => (problems: [...problems, ..._signaturesIn(b, ranges)], scanRanges: ranges);
  _Result fail(String code, int at) {
    problems.add(_p('NFR-8', code, at));
    return done();
  }

  if (!_startsWith(b, _pngMagic)) return fail('NOT_PNG', 0);
  var pos = 8;
  var index = 0;
  var phys = 0;
  var idat = false;
  while (true) {
    if (pos + 12 > b.length) return fail('TRUNCATED', pos);
    final len = _u32(b, pos);
    final end = pos + 12 + len;
    if (end > b.length) return fail('TRUNCATED', pos);
    final type = _chunkName(b, pos + 4);
    if (type != 'IDAT') ranges.add((pos + 8, pos + 8 + len));
    final ok = switch (type) {
      'IHDR' => index == 0,
      'pHYs' => index > 0 && !idat && ++phys == 1,
      'IDAT' => index > 0,
      'IEND' => true,
      _ => false,
    };
    if (index == 0 && type != 'IHDR') return fail('NO_IHDR', pos);
    if (!ok) problems.add(_p('FR-2', type, pos));
    if (type == 'IDAT') idat = true;
    if (type == 'IEND') {
      if (!idat) return fail('NO_IDAT', pos);
      if (end != b.length) problems.add(_p('FR-2', 'IEND', pos)); // data after IEND
      return done();
    }
    index++;
    pos = end;
  }
}

/// FR-12 command body, separate from [main] so the host test can run it.
int runCheck(List<String> args, StringSink out) {
  final Uint8List bytes;
  try {
    if (args.length != 1) throw const FormatException();
    bytes = File(args.single).readAsBytesSync();
  } on Object {
    out.writeln('FAIL unreadable');
    return 2;
  }
  final problems = [...checkFile(bytes), ...canaryHits(bytes)];
  if (problems.any((p) => p.rule == 'NFR-8')) {
    out.writeln('FAIL unreadable');
    return 2;
  }
  if (problems.isEmpty) {
    out.writeln(_startsWith(bytes, _pngMagic) ? 'PASS PNG' : 'PASS JPEG');
    return 0;
  }
  for (final p in problems) {
    out.writeln('FAIL ${p.rule} ${p.name} at offset ${p.offset}');
  }
  return 1;
}

void main(List<String> args) => exitCode = runCheck(args, stdout);
