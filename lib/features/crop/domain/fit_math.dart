import 'crop_types.dart';

/// Which output edges get white borders in Fit (FEAT-008 FR-7): left and
/// right, or top and bottom. Never both.
enum BorderAxis { sides, topBottom }

/// Where the whole oriented image lands inside the W×H output in Fit
/// (FEAT-008 FR-6, FR-7). Output space, physical: not mirrored in RTL.
/// Never logged (FR-34): [toString] is redacted.
final class FitLayout {
  const FitLayout._(this.x, this.y, this.w, this.h, this.target);

  final int x;
  final int y;
  final int w;
  final int h;
  final Target target;

  bool get hasBorders => w != target.width || h != target.height;

  BorderAxis? get axis => !hasBorders ? null : (w < target.width ? BorderAxis.sides : BorderAxis.topBottom);

  /// Image area over output area, 0 < share <= 1.
  double get share => w * h / (target.width * target.height);

  /// Rounded share in percent, 1 to 99; shown only when [hasBorders].
  int get percent {
    final area = target.width * target.height;
    return ((200 * w * h + area) ~/ (2 * area)).clamp(1, 99);
  }

  /// Under [FitMath.smallShare] of the output: Continue needs confirmation (FR-21).
  bool get small => hasBorders && 4 * w * h < target.width * target.height;

  @override
  String toString() => 'FitLayout(redacted)';
}

abstract final class FitMath {
  /// FR-21 threshold [Assumption]; [FitLayout.small] uses the exact integer form `4·w·h < W·H`.
  static const smallShare = 0.25;

  /// Pure integer geometry for oriented source [sw]×[sh] into [t] (FR-6, FR-7,
  /// FR-12): the limiting side fills the target, the other is rounded half up
  /// and clamped to 1..W or 1..H; the odd leftover pixel goes right or bottom.
  static FitLayout layout(int sw, int sh, Target t) {
    final tw = t.width, th = t.height;
    final int w, h;
    if (tw * sh <= th * sw) {
      w = tw;
      h = ((2 * sh * tw + sw) ~/ (2 * sw)).clamp(1, th);
    } else {
      h = th;
      w = ((2 * sw * th + sh) ~/ (2 * sh)).clamp(1, tw);
    }
    return FitLayout._((tw - w) ~/ 2, (th - h) ~/ 2, w, h, t);
  }
}
