import 'dart:io';

import 'package:exact_size/features/compression/domain/pixel_buffer.dart';
import 'package:exact_size/features/crop/data/source_handle.dart';
import 'package:exact_size/features/crop/domain/crop_math.dart';
import 'package:exact_size/features/crop/domain/crop_reducers.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/crop/domain/fit_math.dart';
import 'package:exact_size/features/crop/presentation/crop_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-008-T07: mode state in `CropSession` / `CropController` (FR-2 to FR-5,
/// FR-17, FR-18, FR-22, FR-30, NFR-9; tech section 5). Synthetic sizes only.
SourceInfo src(int w, int h, {int exif = 1}) => SourceInfo(
    rawWidth: w, rawHeight: h, mime: 'image/jpeg', exifOrientation: exif, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);

void main() {
  late ProviderContainer container;
  CropController controller() => container.read(cropControllerProvider.notifier);
  CropSession session() => container.read(cropControllerProvider)!;
  final photo = src(4000, 3000);
  const square = Target(300, 300);

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  test('AC-2.1, AC-2.3: a new pick, end() and a restart give Fill', () {
    controller()
      ..start(photo, square)
      ..setMode(FitMode.fit);
    expect(session().mode, FitMode.fit);
    controller().start(src(4000, 3000), square); // a new pick: another info object
    expect(session().mode, FitMode.fill);
    controller()
      ..setMode(FitMode.fit)
      ..end()
      ..start(photo, square);
    expect(session().mode, FitMode.fill);
    container.dispose();
    container = ProviderContainer(); // restart: nothing persisted
    controller().start(photo, square);
    expect(session().mode, FitMode.fill);
  });

  test('AC-2.4: going back keeps Fit; a new W×H keeps Fit and recomputes the geometry', () {
    controller()
      ..start(photo, square)
      ..setMode(FitMode.fit)
      ..start(photo, square);
    expect(session().mode, FitMode.fit);
    expect(session().fit!.h, 225);
    controller().start(photo, const Target(400, 100));
    expect(session().mode, FitMode.fit);
    final l = session().fit!;
    expect((l.w, l.h, l.axis), (133, 100, BorderAxis.sides));
  });

  test('AC-3.1: drag and zoom, then Fit, then Fill gives an equal CropState', () {
    controller()
      ..start(photo, square)
      ..pinch(1.7, 1200, 900)
      ..drag(-150, 60);
    final before = session().crop;
    controller()
      ..setMode(FitMode.fit)
      ..setMode(FitMode.fill);
    expect(session().crop, before);
    expect(session().cropRect, CropMath.toCropRect(before, photo, square));
  });

  test('AC-3.2: rotate in Fit, then Fill gives CropMath.initial for the new turns', () {
    controller()
      ..start(photo, square)
      ..pinch(1.7, 1200, 900)
      ..setMode(FitMode.fit)
      ..perform(CropAction.rotateClockwise)
      ..setMode(FitMode.fill);
    expect(session().crop, CropMath.initial(photo, square, quarterTurns: 1));
  });

  test('Fit: cropRect is the whole oriented image and the render request carries the mode', () {
    final exif6 = src(3000, 4000, exif: 6); // oriented 4000×3000
    controller()
      ..start(exif6, square)
      ..setMode(FitMode.fit);
    expect(session().cropRect, const CropRect(0, 0, 4000, 3000));
    final r = session().renderRequest(SourceHandle('file:///synthetic/photo.jpg'));
    expect(r.mode, FitMode.fit);
    expect(r.cropRect, const CropRect(0, 0, 4000, 3000));
  });

  test('AC-6.2, FR-22: Fit upscaleFactor is min(W/sw, H/sh) = 3.0 for 2×100 into 300×300', () {
    controller()
      ..start(src(2, 100), square)
      ..setMode(FitMode.fit);
    expect(session().upscaleFactor, 3.0);
  });

  test('FR-17: move, zoom, centre, reset and gestures do nothing in Fit; rotate acts', () {
    controller()
      ..start(photo, square)
      ..setMode(FitMode.fit);
    final before = session().crop;
    for (final a in [CropAction.moveLeft, CropAction.moveUp, CropAction.zoomIn, CropAction.zoomOut, CropAction.centre, CropAction.reset]) {
      controller().perform(a);
    }
    controller()
      ..drag(100, 100)
      ..pinch(2, 10, 10)
      ..handle(Corner.values.first, 20, 20);
    expect(session().crop, before);
    controller().perform(CropAction.rotateCounterclockwise);
    expect(session().crop.quarterTurns, 3);
    expect(session().fit!.axis, BorderAxis.sides); // 3000×4000 after the turn
  });

  test('NFR-9: 20 rapid toggles keep the state', () {
    controller()
      ..start(photo, square)
      ..pinch(1.4, 2000, 1500);
    final before = session().crop;
    for (var i = 0; i < 20; i++) {
      controller().setMode(i.isEven ? FitMode.fit : FitMode.fill);
    }
    expect(session().mode, FitMode.fill);
    expect(session().crop, before);
  });

  test('FR-18, FR-30: each announcement once per change', () {
    controller().start(photo, square);
    controller().setMode(FitMode.fit);
    expect(session().announcements.whereType<ModeAnnouncement>().map((a) => a.mode), [FitMode.fit]);
    final b = session().announcements.whereType<BordersAnnouncement>().single;
    expect((b.axis, b.percent), (BorderAxis.topBottom, 75));

    final unchanged = session();
    controller().setMode(FitMode.fit); // no change: no new state, so nothing is announced again
    expect(session(), same(unchanged));

    controller().perform(CropAction.rotateClockwise); // borders move to the sides
    final turned = session().announcements.whereType<BordersAnnouncement>().single;
    expect(turned.axis, BorderAxis.sides);
    expect(session().announcements.whereType<ModeAnnouncement>(), isEmpty);

    controller().perform(CropAction.rotateClockwise); // back to top/bottom: changed again
    expect(session().announcements.whereType<BordersAnnouncement>(), hasLength(1));
    final still = session();
    controller().perform(CropAction.moveLeft); // a no-op: no new state, nothing announced
    expect(session(), same(still));

    controller().setMode(FitMode.fill);
    expect(session().announcements.whereType<ModeAnnouncement>().map((a) => a.mode), [FitMode.fill]);
    expect(session().announcements.whereType<BordersAnnouncement>(), isEmpty);
  });

  test('same shape: Fit has no borders and no borders announcement (FR-13)', () {
    controller()
      ..start(photo, const Target(400, 300))
      ..setMode(FitMode.fit);
    expect(session().fit!.hasBorders, isFalse);
    expect(session().announcements.whereType<BordersAnnouncement>(), isEmpty);
  });

  test('FR-34: session and layout text hold no geometry digits', () {
    controller()
      ..start(photo, square)
      ..setMode(FitMode.fit);
    expect('${session()} ${session().fit}', isNot(matches(RegExp(r'\d'))));
  });

  test('FR-3, FR-5: no persistence and no new spec field for the mode under lib/', () {
    final crop = Directory('lib/features/crop').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    for (final f in crop) {
      final text = f.readAsStringSync();
      expect(text.contains('shared_preferences'), isFalse, reason: f.path);
      expect(RegExp(r'writeAs(String|Bytes)').hasMatch(text), isFalse, reason: f.path);
      expect(RegExp(r'(log|print|debugPrint)\([^)]*\bmode\b').hasMatch(text), isFalse, reason: f.path);
    }
    for (final p in ['lib/features/target/domain/target_spec.dart', ...Directory('lib/features/presets').listSync(recursive: true).whereType<File>().map((f) => f.path).where((p) => p.endsWith('.dart'))]) {
      expect(RegExp(r'FitMode|\bfitMode\b').hasMatch(File(p).readAsStringSync()), isFalse, reason: p);
    }
  });
}
