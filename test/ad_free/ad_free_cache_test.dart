import 'dart:io';

import 'package:exact_size/features/ad_free/data/ad_free_cache.dart';
import 'package:exact_size/features/ad_free/data/ad_free_log.dart';
import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-026-T03 (FR-5, FR-6, FR-23, NFR-3): the cache file and the enum-only log.
void main() {
  late Directory dir;
  late AdFreeCache cache;
  final record = AdFreeRecord(AdFreeState.adFree, DateTime.utc(2026, 12, 5));
  File file() => File('${dir.path}/${AdFreeCache.fileName}');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('ad_free_cache_test');
    cache = AdFreeCache(directory: () async => dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('missing file is no cache; a write round-trips with exactly the record', () async {
    expect(await cache.read(), isNull);
    expect(await cache.write(record), isTrue);
    final back = (await cache.read())!;
    expect((back.state, back.verifiedAt), (record.state, record.verifiedAt));
    expect(file().readAsStringSync(), record.encode());
    expect(dir.listSync().map((e) => e.uri.pathSegments.last), [AdFreeCache.fileName]);
  });

  test('corrupt and truncated files are no cache and never throw', () async {
    for (final text in ['garbage', record.encode().substring(0, 12), '']) {
      file().writeAsStringSync(text);
      expect(await cache.read(), isNull, reason: text);
    }
    file().writeAsBytesSync([0xff, 0xfe, 0x00]);
    expect(await cache.read(), isNull);
  });

  test('a write interrupted before rename leaves the old record', () async {
    await cache.write(record);
    File('${file().path}.tmp').writeAsStringSync('{"v":1,"state":"notAd');
    expect((await cache.read())!.state, AdFreeState.adFree);
    await cache.write(AdFreeRecord(AdFreeState.notAdFree, record.verifiedAt));
    expect((await cache.read())!.state, AdFreeState.notAdFree);
  });

  test('a read slower than 1 s, or a directory error, is no cache; a write error returns false', () async {
    await cache.write(record);
    final slow = AdFreeCache(directory: () => Future.delayed(const Duration(milliseconds: 1200), () => dir));
    expect(await slow.read(), isNull);
    final broken = AdFreeCache(directory: () async => throw const FileSystemException('no dir'));
    expect(await broken.read(), isNull);
    expect(await broken.write(record), isFalse);
  });

  test('each log line is the enum code and nothing else', () {
    final lines = <String>[];
    final log = AdFreeLog(lines.add);
    for (final o in AdFreeOutcome.values) {
      log.log(o);
    }
    expect(lines, [for (final o in AdFreeOutcome.values) 'exactsize.adfree outcome=${o.code}']);
    expect(lines.every((l) => RegExp(r'^exactsize\.adfree outcome=[A-Z_]+$').hasMatch(l)), isTrue);
  });
}
