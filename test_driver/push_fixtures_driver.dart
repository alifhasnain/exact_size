import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

import '../tool/metadata/check_output.dart';

/// FEAT-002-T04 driver: copies decoder fixtures into the app's private files
/// folder (`files/fixtures/`) with `adb` + `run-as` (debug and profile builds
/// are debuggable), then hands over to the normal integration driver. The test
/// waits for the `.ready` marker written last.
///
/// ```
/// DEVICE=[id] LARGE_DIR=[dir with large_* files, optional] \
///   flutter drive --driver test_driver/push_fixtures_driver.dart \
///     --target integration_test/decode_matrix.dart -d [id]
/// ```
const _package = 'com.trinomiallabs.exactsize';
const _tmp = '/data/local/tmp/exactsize_fixtures';

Future<void> main() async {
  final device = Platform.environment['DEVICE'];
  Future<void> adb(List<String> args) async {
    final r = await Process.run('adb', [if (device != null) ...['-s', device], ...args]);
    if (r.exitCode != 0) throw StateError('adb ${args.join(' ')}: ${r.stderr}');
  }

  final dirs = [
    'test_support/crop_fixtures',
    ?Platform.environment['LARGE_DIR'],
  ];
  await adb(['shell', 'rm -rf $_tmp && mkdir -p $_tmp']);
  for (final dir in dirs) {
    for (final f in Directory(dir).listSync().whereType<File>()) {
      if (f.path.endsWith('.md')) continue;
      await adb(['push', f.path, '$_tmp/']);
    }
  }
  await adb(['shell', 'chmod 644 $_tmp/*']);
  await adb([
    'shell',
    "run-as $_package sh -c 'rm -rf files/fixtures && mkdir -p files/fixtures && cp $_tmp/* files/fixtures/ && touch files/fixtures/.ready'",
  ]);
  await adb(['shell', 'rm -rf $_tmp']);
  await adb(['logcat', '-c']); // FEAT-018 FR-10: scan only this run's log
  await integrationDriver(responseDataCallback: (data) async {
    final log = await Process.run('adb', [if (device != null) ...['-s', device], 'logcat', '-d'], stdoutEncoding: null);
    final hits = canaryHits(log.stdout as List<int>);
    if (log.exitCode != 0 || hits.isNotEmpty) {
      // IDs only; never the log line or the token.
      stderr.writeln('FEAT-018 FR-10 logcat scan failed: ${log.exitCode != 0 ? 'logcat unreadable' : hits.map((h) => h.name).join(', ')}');
      exit(1);
    }
    stdout.writeln('FEAT-018 FR-10 logcat scan: 0 canary hits');
    await _saveScreenshots(data);
  });
}

/// Writes screenshots taken with `binding.takeScreenshot` to
/// `build/<target>/<name>.png` (FEAT-005-T17), then the usual response file.
/// Synthetic content only; never committed.
Future<void> _saveScreenshots(Map<String, dynamic>? data) async {
  final shots = (data?['screenshots'] as List<dynamic>?) ?? const [];
  for (final s in shots.cast<Map<String, dynamic>>()) {
    final f = File('build/screenshots/${s['screenshotName']}.png')..createSync(recursive: true);
    f.writeAsBytesSync((s['bytes'] as List<dynamic>).cast<int>());
  }
  await writeResponseData(data?..remove('screenshots'));
}
