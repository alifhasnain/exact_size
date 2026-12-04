import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../compression/domain/pixel_buffer.dart';
import '../data/crop_renderer.dart';
import '../data/source_handle.dart';
import '../domain/crop_math.dart';
import '../domain/crop_reducers.dart';
import '../domain/crop_types.dart';
import '../domain/fit_math.dart';
import 'crop_messages.dart';

/// Non-gesture crop actions: TalkBack custom actions (FR-5) and the visible
/// buttons (FR-5, FR-21, FR-27). Each calls the same reducer as the gesture.
enum CropAction {
  moveLeft,
  moveRight,
  moveUp,
  moveDown,
  zoomIn,
  zoomOut,
  centre,
  reset,
  rotateClockwise,
  rotateCounterclockwise,
}

/// Something to announce politely (AC-9.1, AC-9.3, AC-9.4). Typed, so the
/// controller needs no localisation; [CropAnnouncement.text] renders it.
/// Carries no file name, path or EXIF value.
sealed class CropAnnouncement {
  const CropAnnouncement();

  String text(CropMessages m, Target t) => switch (this) {
        AreaStateAnnouncement(:final zoom, :final position) => m.areaState(zoom, position),
        EdgeAnnouncement(:final edge) => m.edgeReached(edge)!,
        UpscaleAnnouncement(:final level, :final factor) => m.upscaleAnnouncement(level, factor, t),
        // shortcut: no text until FEAT-008-T11 adds the keys (after the T10 design gate);
        // nothing on screen calls setMode before T16, so these are never rendered earlier.
        ModeAnnouncement() || BordersAnnouncement() => throw StateError('FEAT-008 strings not added yet'),
      };
}

/// Crop area state after an action: zoom relative to cover, part of the photo shown.
final class AreaStateAnnouncement extends CropAnnouncement {
  const AreaStateAnnouncement(this.zoom, this.position);
  final double zoom;
  final CropPosition position;
}

final class EdgeAnnouncement extends CropAnnouncement {
  const EdgeAnnouncement(this.edge);
  final Edge edge;
}

/// The upscale level crossed 1.0 or 2.0 (FR-11).
final class UpscaleAnnouncement extends CropAnnouncement {
  const UpscaleAnnouncement(this.level, this.factor);
  final UpscaleLevel level;
  final double factor;
}

/// The mode changed (FEAT-008 FR-30). Never logged (FR-34).
final class ModeAnnouncement extends CropAnnouncement {
  const ModeAnnouncement(this.mode);
  final FitMode mode;
}

/// Fit borders appeared or changed axis or share (FEAT-008 FR-18). Never logged (FR-34).
final class BordersAnnouncement extends CropAnnouncement {
  const BordersAnnouncement(this.axis, this.percent);
  final BorderAxis axis;
  final int percent;
}

/// Crop state of the current flow session; nothing is persisted (FR-13, FR-20;
/// FEAT-008 FR-3: the mode lives here only, for the current image).
final class CropSession {
  const CropSession({
    required this.info,
    required this.target,
    required this.crop,
    this.mode = FitMode.fill,
    this.savedFill,
    this.announcements = const [],
  });

  final SourceInfo info;
  final Target target;

  /// The Fill crop, or in Fit the initial crop that carries the rotation.
  final CropState crop;

  /// FEAT-008: Fill (default) or Fit. Never logged (FR-34).
  final FitMode mode;

  /// FEAT-008 FR-4: the Fill crop held while in Fit, restored on the way back
  /// when the rotation is unchanged.
  final CropState? savedFill;

  /// Announcements produced by the last update, in order; empty for most
  /// gesture updates.
  final List<CropAnnouncement> announcements;

  (int, int) get _oriented => CropMath.orientedSize(info, crop.quarterTurns);

  /// Fit: the whole oriented image. Fill: the rounded crop.
  CropRect get cropRect {
    if (mode == FitMode.fill) return CropMath.toCropRect(crop, info, target);
    final (sw, sh) = _oriented;
    return CropRect(0, 0, sw, sh);
  }

  /// Fit: the content's enlargement `min(W/sw, H/sh)` (FEAT-008 FR-22).
  double get upscaleFactor {
    if (mode == FitMode.fill) return CropMath.upscaleFactor(cropRect, target);
    final (sw, sh) = _oriented;
    return math.min(target.width / sw, target.height / sh);
  }

  UpscaleLevel get upscaleLevel => UpscaleLevel.of(upscaleFactor);

  /// FEAT-008 geometry in Fit; null in Fill.
  FitLayout? get fit {
    if (mode == FitMode.fill) return null;
    final (sw, sh) = _oriented;
    return FitMath.layout(sw, sh, target);
  }

  /// The render for the current crop. Continue uses it, and FEAT-015's switched
  /// run calls it again for the same session; equal inputs give byte-identical
  /// output on one device (FEAT-002 AC-8.3).
  RenderRequest renderRequest(SourceHandle src) =>
      RenderRequest(src: src, info: info, cropRect: cropRect, quarterTurns: crop.quarterTurns, target: target, mode: mode);

  CropSession _with({CropState? crop, FitMode? mode, CropState? savedFill, List<CropAnnouncement> announcements = const []}) =>
      CropSession(
        info: info,
        target: target,
        crop: crop ?? this.crop,
        mode: mode ?? this.mode,
        savedFill: savedFill ?? this.savedFill,
        announcements: announcements,
      );

  @override
  String toString() => 'CropSession(redacted)';
}

/// Kept alive for the flow session (Riverpod 3 providers are not auto-disposed);
/// the flow calls [CropController.end] when it finishes.
final cropControllerProvider = NotifierProvider<CropController, CropSession?>(CropController.new);

/// Holds [CropState] for one flow session and turns gestures and actions into
/// reducer calls and announcements. No widgets.
class CropController extends Notifier<CropSession?> {
  @override
  CropSession? build() => null;

  /// Opens the crop screen for [info] and [target]. Returning to the screen in
  /// the same session with the same source and target keeps the crop, zoom,
  /// rotation and mode (AC-8.4; FEAT-008 section 5). The same image with a new
  /// W×H keeps the mode and starts from the initial crop. A new image starts in Fill.
  void start(SourceInfo info, Target target) {
    final s = state;
    if (s != null && identical(s.info, info) && s.target == target) {
      state = s._with();
      return;
    }
    final mode = s != null && identical(s.info, info) ? s.mode : FitMode.fill;
    state = CropSession(info: info, target: target, crop: CropMath.initial(info, target), mode: mode);
  }

  /// FEAT-008 FR-2, FR-4: Fill to Fit keeps the Fill crop aside; Fit to Fill
  /// restores it when the rotation is unchanged, else starts from the initial
  /// crop for the current rotation (AC-3.2). Announces the mode once, plus the
  /// borders and any upscale threshold crossing.
  void setMode(FitMode mode) {
    final s = state;
    if (s == null || s.mode == mode) return;
    final CropSession next;
    if (mode == FitMode.fit) {
      next = s._with(mode: mode, savedFill: s.crop);
    } else {
      final saved = s.savedFill;
      final crop = saved != null && saved.quarterTurns == s.crop.quarterTurns
          ? saved
          : CropMath.initial(s.info, s.target, quarterTurns: s.crop.quarterTurns);
      next = CropSession(info: s.info, target: s.target, crop: crop);
    }
    state = next._with(announcements: [
      ModeAnnouncement(mode),
      ?_bordersChange(s, next),
      ?_upscaleChange(s, next),
    ]);
  }

  /// Flow finished or abandoned: drop all state.
  void end() => state = null;

  // Gestures: only an upscale threshold crossing is announced, never each update.

  // In Fit there is nothing to move or zoom (FEAT-008 FR-17): gestures do nothing.

  void drag(double dx, double dy) => _gesture((s, i, t) => CropReducers.drag(s, dx, dy, i, t));

  void pinch(double scale, double fx, double fy) => _gesture((s, i, t) => CropReducers.pinch(s, scale, fx, fy, i, t));

  void handle(Corner corner, double dx, double dy) =>
      _gesture((s, i, t) => CropReducers.handle(s, corner, dx, dy, i, t));

  /// Runs [action] through the same reducers as the gestures and announces the
  /// new state, or the edge reached, plus any upscale threshold crossing.
  void perform(CropAction action) {
    final s = state;
    if (s == null) return;
    if (s.mode == FitMode.fit) return _performFit(s, action);
    final (info, t, c) = (s.info, s.target, s.crop);
    Edge edge = Edge.none;
    CropState move(MoveDirection d) {
      final r = CropReducers.move(c, d, info, t);
      edge = r.edgeReached;
      return r.state;
    }

    final next = switch (action) {
      CropAction.moveLeft => move(MoveDirection.left),
      CropAction.moveRight => move(MoveDirection.right),
      CropAction.moveUp => move(MoveDirection.up),
      CropAction.moveDown => move(MoveDirection.down),
      CropAction.zoomIn => CropReducers.zoom(c, zoomIn: true, info: info, t: t),
      CropAction.zoomOut => CropReducers.zoom(c, zoomIn: false, info: info, t: t),
      CropAction.centre => CropReducers.centre(c, info, t),
      CropAction.reset => CropReducers.reset(info, t),
      CropAction.rotateClockwise => CropReducers.rotate(c, clockwise: true, info: info, t: t),
      CropAction.rotateCounterclockwise => CropReducers.rotate(c, clockwise: false, info: info, t: t),
    };
    final updated = CropSession(info: info, target: t, crop: next);
    state = CropSession(
      info: info,
      target: t,
      crop: next,
      announcements: [
        if (edge != Edge.none) EdgeAnnouncement(edge) else areaState(updated),
        ?_upscaleChange(s, updated),
      ],
    );
  }

  /// Fit: only rotation acts; the crop becomes the initial one for the new
  /// turns (FEAT-008 section 5). Move, zoom, centre and reset do nothing (FR-17).
  void _performFit(CropSession s, CropAction action) {
    final turns = switch (action) {
      CropAction.rotateClockwise => s.crop.quarterTurns + 1,
      CropAction.rotateCounterclockwise => s.crop.quarterTurns + 3,
      _ => null,
    };
    if (turns == null) return;
    final next = s._with(crop: CropMath.initial(s.info, s.target, quarterTurns: turns % 4));
    state = next._with(announcements: [?_bordersChange(s, next), ?_upscaleChange(s, next)]);
  }

  void _gesture(CropState Function(CropState, SourceInfo, Target) reduce) {
    final s = state;
    if (s == null || s.mode == FitMode.fit) return;
    final next = CropSession(info: s.info, target: s.target, crop: reduce(s.crop, s.info, s.target));
    state = CropSession(
      info: s.info,
      target: s.target,
      crop: next.crop,
      announcements: [?_upscaleChange(s, next)],
    );
  }

  /// Borders that appear, or change axis or percent (FEAT-008 FR-18).
  static BordersAnnouncement? _bordersChange(CropSession before, CropSession after) {
    final b = before.fit, a = after.fit;
    if (a == null || !a.hasBorders) return null;
    if (b != null && b.hasBorders && b.axis == a.axis && b.percent == a.percent) return null;
    return BordersAnnouncement(a.axis!, a.percent);
  }

  static UpscaleAnnouncement? _upscaleChange(CropSession before, CropSession after) {
    final level = after.upscaleLevel;
    return level == before.upscaleLevel ? null : UpscaleAnnouncement(level, after.upscaleFactor);
  }

  /// Zoom and position of the crop area, for its label and announcements.
  static AreaStateAnnouncement areaState(CropSession s) {
    final (sw, sh) = CropMath.orientedSize(s.info, s.crop.quarterTurns);
    final c = s.crop;
    final ch = c.cw * s.target.height / s.target.width;
    // Where the crop sits inside the room it can move in, by thirds.
    int third(double centre, double size, double extent) {
      final room = extent - size;
      if (room <= 1e-9) return 1;
      final f = (centre - size / 2) / room;
      return f < 1 / 3 ? 0 : (f > 2 / 3 ? 2 : 1);
    }

    final position = switch ((third(c.cx, c.cw, sw.toDouble()), third(c.cy, ch, sh.toDouble()))) {
      (0, 0) => CropPosition.topLeft,
      (1, 0) => CropPosition.top,
      (2, 0) => CropPosition.topRight,
      (0, 1) => CropPosition.left,
      (2, 1) => CropPosition.right,
      (0, 2) => CropPosition.bottomLeft,
      (1, 2) => CropPosition.bottom,
      (2, 2) => CropPosition.bottomRight,
      _ => CropPosition.centre,
    };
    return AreaStateAnnouncement(CropMath.coverWidth(sw, sh, s.target) / c.cw, position);
  }
}
