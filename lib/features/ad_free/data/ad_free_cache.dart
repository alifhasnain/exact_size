/// The app-private ad-free cache file (FEAT-026 tech section 5, FR-5, NFR-3).
library;

import 'dart:async';
import 'dart:io';

import 'package:exact_size/features/ad_free/domain/ad_free_record.dart';
import 'package:path_provider/path_provider.dart';

class AdFreeCache {
  AdFreeCache({Future<Directory> Function()? directory}) : _directory = directory ?? getApplicationSupportDirectory;

  static const fileName = 'ad_free.json';

  /// The state must be known within 1 s of start (FR-3a); a slower read counts as no cache.
  static const readCap = Duration(seconds: 1);

  final Future<Directory> Function() _directory;

  /// Null for a missing, unreadable, invalid or slow file. Never throws.
  Future<AdFreeRecord?> read() async {
    try {
      return await _read().timeout(readCap);
    } on Object {
      return null;
    }
  }

  Future<AdFreeRecord?> _read() async {
    final file = File('${(await _directory()).path}/$fileName');
    if (!await file.exists()) return null;
    return AdFreeRecord.parse(await file.readAsString());
  }

  /// Temp file, then rename: an interrupted write leaves the old record (NFR-3). Returns false on any I/O error.
  Future<bool> write(AdFreeRecord record) async {
    try {
      final dir = await _directory();
      final tmp = File('${dir.path}/$fileName.tmp');
      await tmp.writeAsString(record.encode(), flush: true);
      await tmp.rename('${dir.path}/$fileName');
      return true;
    } on Object {
      return false;
    }
  }
}
