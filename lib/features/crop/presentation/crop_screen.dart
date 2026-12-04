import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/semantics.dart' show CustomSemanticsAction, SemanticsService;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../compression/data/compression_runner.dart' show CancelSignal;
import '../../compression/data/native_pixel_buffer.dart';
import '../../compression/domain/pixel_buffer.dart';
import '../data/crop_renderer.dart';
import '../data/source_handle.dart';
import '../domain/crop_types.dart';
import '../domain/target_check.dart';
import '../../../ui/booth.dart';
import 'crop_canvas.dart';
import 'crop_controller.dart';
import 'crop_messages.dart';
import 'recents_guard.dart';

/// Runs one render; replaceable in tests.
typedef CropRenderFn = Future<RenderResult> Function(RenderRequest request, CancelSignal cancel);

Future<RenderResult> _defaultRender(RenderRequest request, CancelSignal cancel) =>
    const CropRenderer().render(request, cancel: cancel);

/// The crop screen (FEAT-002; direction: the ID photo booth, surface brief in
/// .impeccable/surfaces/; gate G3). Booth cabin on top (start side in
/// landscape), then notices, the control plate, and the print slot beside
/// the flash-amber Continue key. Render, progress and errors are wired in T25.
class CropScreen extends ConsumerStatefulWidget {
  const CropScreen({
    super.key,
    required this.src,
    required this.preview,
    required this.info,
    required this.target,
    required this.onContinue,
    required this.onChooseAnother,
    this.render = _defaultRender,
    this.recentsBinding = const AndroidRecentsBinding(),
    this.backgroundRule = false,
  });

  /// The original, re-opened read-only by the render (FR-7).
  final SourceHandle src;
  final ui.Image preview;
  final SourceInfo info;
  final Target target;

  /// Hand-off of the exact W×H buffer; ownership moves to the callee
  /// (ADR-003; FEAT-004 wiring is FEAT-004-T27).
  final void Function(PixelBuffer pixels) onContinue;
  final VoidCallback onChooseAnother;
  final CropRenderFn render;
  final RecentsBinding recentsBinding;

  /// FEAT-008 FR-20: the applied form preset has a background rule.
  final bool backgroundRule;

  /// Progress shows only for renders slower than this (FR-18).
  static const progressDelay = Duration(milliseconds: 500);

  @override
  ConsumerState<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends ConsumerState<CropScreen> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  /// A new source or target re-initialises the frame (AC-2.2).
  @override
  void didUpdateWidget(CropScreen old) {
    super.didUpdateWidget(old);
    if (!identical(old.info, widget.info) || old.target != widget.target) _start();
  }

  // Providers may not change while the tree builds.
  void _start() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) ref.read(cropControllerProvider.notifier).start(widget.info, widget.target);
  });

  var _busy = false, _showProgress = false;
  CancelSignal? _cancel;
  Timer? _progressTimer;

  @override
  void dispose() {
    _progressTimer?.cancel();
    _cancel?.cancel(); // the render frees its memory and reports CANCELLED
    super.dispose();
  }

  /// Continue (US-2): one render at a time. One confirmation first that lists
  /// every reason (FEAT-008 FR-21): a small Fit image, then a strong enlargement.
  Future<void> _continue(CropSession s, CropMessages m, AppLocalizations l10n) async {
    if (_busy) return;
    setState(() => _busy = true);
    final fit = s.fit;
    final reasons = [
      if (fit != null && fit.small) m.fitSmall(fit),
      if (s.upscaleLevel == UpscaleLevel.strong) m.confirmEnlarge(s.upscaleFactor),
    ];
    if (reasons.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [for (final r in reasons) Text(r)],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cropButtonChooseAnother)),
            TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.cropButtonContinueAnyway)),
          ],
        ),
      );
      if (!mounted) return;
      if (ok != true) {
        setState(() => _busy = false);
        if (ok == false) widget.onChooseAnother();
        return;
      }
    }

    final cancel = _cancel = CancelSignal();
    _progressTimer = Timer(CropScreen.progressDelay, () {
      if (mounted) setState(() => _showProgress = true);
    });
    final r = await widget.render(s.renderRequest(widget.src), cancel);
    _progressTimer?.cancel();
    _cancel = null;
    cancel.dispose();
    if (!mounted) {
      if (r case RenderOk(pixels: final NativePixelBuffer p)) p.free();
      return;
    }
    setState(() => _busy = _showProgress = false);
    switch (r) {
      case RenderOk(:final pixels):
        widget.onContinue(pixels);
      case RenderErr(reason: Reason.cancelled):
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m.reason(Reason.cancelled))));
      case RenderErr(:final reason):
        await _showError(reason, m, l10n);
    }
  }

  /// One message and one next action per reason (PRD section 8).
  Future<void> _showError(Reason reason, CropMessages m, AppLocalizations l10n) async {
    final fixTarget = reason == Reason.invalidTargetDimensions;
    final chooseAnother = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(m.reason(reason, targetMessage: fixTarget ? checkTarget(widget.target) : null)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, !fixTarget),
            child: Text(fixTarget ? MaterialLocalizations.of(context).okButtonLabel : l10n.cropButtonChooseAnother),
          ),
        ],
      ),
    );
    if (chooseAnother == true && mounted) widget.onChooseAnother();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final m = CropMessages(l10n);
    final session = ref.watch(cropControllerProvider);
    final controller = ref.read(cropControllerProvider.notifier);
    ref.listen(cropControllerProvider, (_, next) {
      if (next == null) return;
      for (final a in next.announcements) {
        unawaited(
          SemanticsService.sendAnnouncement(View.of(context), a.text(m, next.target), Directionality.of(context)),
        );
      }
    });

    final s = session != null && identical(session.info, widget.info) && session.target == widget.target
        ? session
        : null;
    final fit = s?.fit;
    final canvas = s == null
        ? const ColoredBox(color: CropCanvas.background, child: SizedBox.expand())
        : Semantics(
            // FR-5, AC-9.1: purpose and state, plus the non-gesture actions. Fit: technical
            // facts only and no move or zoom actions (FEAT-008 FR-17, FR-31).
            label: fit != null ? m.fitAreaLabel(fit) : CropController.areaState(s).text(m, s.target),
            customSemanticsActions: fit != null ? null : {
              for (final (a, label) in [
                (CropAction.moveLeft, l10n.cropButtonMoveLeft),
                (CropAction.moveRight, l10n.cropButtonMoveRight),
                (CropAction.moveUp, l10n.cropButtonMoveUp),
                (CropAction.moveDown, l10n.cropButtonMoveDown),
                (CropAction.zoomIn, l10n.cropButtonZoomIn),
                (CropAction.zoomOut, l10n.cropButtonZoomOut),
                (CropAction.centre, l10n.cropButtonCentre),
                (CropAction.reset, l10n.cropButtonReset),
              ])
                CustomSemanticsAction(label: label): () => controller.perform(a),
            },
            child: CropCanvas(
              preview: widget.preview,
              info: s.info,
              target: s.target,
              crop: s.crop,
              onDrag: controller.drag,
              onPinch: controller.pinch,
              onHandle: controller.handle,
              handleLabel: m.handleLabel,
              fit: fit,
            ),
          );

    return RecentsGuard(
      binding: widget.recentsBinding,
      child: Theme(
        data: Booth.theme(Theme.of(context)),
        child: Stack(
          children: [
            Scaffold(
              appBar: AppBar(title: BoothSpecCell(m.size(widget.target))),
              body: SafeArea(
                top: false,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final landscape = box.maxWidth > box.maxHeight && box.maxWidth >= 600;
                    final panel = _Panel(
                      session: s,
                      preview: widget.preview,
                      messages: m,
                      l10n: l10n,
                      thin: CropFrameLayout.of(box.biggest, widget.target).thin,
                      onAction: controller.perform,
                      onMode: controller.setMode,
                      backgroundRule: widget.backgroundRule,
                      onContinue: s == null || _busy ? null : () => _continue(s, m, l10n),
                    );
                    if (landscape) {
                      return Row(
                        children: [
                          Expanded(child: canvas),
                          SizedBox(width: 340, child: SingleChildScrollView(child: panel)),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Expanded(child: canvas),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
                          child: SingleChildScrollView(child: panel),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (_showProgress) _Progress(onCancel: () => _cancel?.cancel()),
          ],
        ),
      ),
    );
  }
}

/// Render progress after 500 ms, cancellable (FR-18). Blocks the screen
/// underneath so the crop cannot change mid-render.
class _Progress extends StatelessWidget {
  const _Progress({required this.onCancel});
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: ColoredBox(
      color: const Color(0xB3000000),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 24,
          children: [
            const CircularProgressIndicator(color: Booth.flash),
            TextButton(onPressed: onCancel, child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          ],
        ),
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.session,
    required this.preview,
    required this.messages,
    required this.l10n,
    required this.thin,
    required this.onAction,
    required this.onMode,
    required this.backgroundRule,
    required this.onContinue,
  });

  final CropSession? session;
  final ui.Image preview;
  final CropMessages messages;
  final AppLocalizations l10n;
  final bool thin;
  final void Function(CropAction) onAction;
  final void Function(FitMode) onMode;
  final bool backgroundRule;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final fit = s?.fit;
    final notices = <(IconData, String)>[
      // FEAT-008 FR-18, FR-13: the borders notice, or the same-shape note.
      if (fit != null && fit.hasBorders) (Icons.border_outer, messages.fitBorders(fit)!),
      if (fit != null && !fit.hasBorders) (Icons.info_outline, l10n.fitSameShape),
      if (s != null && s.upscaleLevel != UpscaleLevel.none)
        (
          s.upscaleLevel == UpscaleLevel.strong ? Icons.warning_amber_rounded : Icons.info_outline,
          messages.upscaleNotice(s.upscaleFactor, s.target)!,
        ),
      if (s != null && s.info.isAnimated) (Icons.gif_box_outlined, messages.animatedNotice),
      if (thin) (Icons.touch_app_outlined, messages.limitedPrecisionHint),
    ];
    Widget tool(CropAction a, IconData icon, String label, {bool repeat = false}) =>
        _ToolButton(icon: icon, label: label, repeat: repeat, onPressed: s == null ? null : () => onAction(a));
    void Function()? act(CropAction a) => s == null ? null : () => onAction(a);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s != null) ...[
            _ModeControl(mode: s.mode, l10n: l10n, onMode: onMode),
            const SizedBox(height: 8),
            // The selected mode's meaning, always visible (design.md; not a live region:
            // the mode change is announced once by the controller).
            Text(
              s.mode == FitMode.fill ? l10n.fitModeFillHint : l10n.fitModeFitHint,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Booth.text),
            ),
            const SizedBox(height: 12),
          ],
          Semantics(
            liveRegion: true,
            child: Column(
              children: [for (final (icon, text) in notices) BoothNotice(icon: icon, text: text)],
            ),
          ),
          // FEAT-008 FR-19: fixed, non-blocking, outside the live region (it does not change).
          if (fit != null && fit.hasBorders)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const Icon(Icons.rule, size: 20, color: Booth.text),
                  Expanded(
                    child: Text(
                      // FR-20: the stronger line when the applied preset has a background rule.
                      backgroundRule ? l10n.fitPresetBackgroundNote : l10n.fitFormRuleNote,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Booth.text),
                    ),
                  ),
                ],
              ),
            ),
          // The control plate.
          DecoratedBox(
            decoration: BoxDecoration(color: Booth.plate, borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Column(
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      _Group([
                        tool(
                          CropAction.rotateCounterclockwise,
                          Icons.rotate_left,
                          l10n.cropButtonRotateCounterclockwise,
                        ),
                        tool(CropAction.rotateClockwise, Icons.rotate_right, l10n.cropButtonRotateClockwise),
                        // Fit: only rotate acts (FEAT-008 FR-17, OQ-T1); the rest is not built.
                        if (fit == null) ...[
                          tool(CropAction.zoomOut, Icons.zoom_out, l10n.cropButtonZoomOut, repeat: true),
                          tool(CropAction.zoomIn, Icons.zoom_in, l10n.cropButtonZoomIn, repeat: true),
                        ],
                      ]),
                      // Physical directions: never mirrored in RTL (FR-23).
                      if (fit == null)
                        Directionality(
                        textDirection: TextDirection.ltr,
                        child: _Group([
                          tool(CropAction.moveLeft, Icons.west, l10n.cropButtonMoveLeft, repeat: true),
                          tool(CropAction.moveUp, Icons.north, l10n.cropButtonMoveUp, repeat: true),
                          tool(CropAction.moveDown, Icons.south, l10n.cropButtonMoveDown, repeat: true),
                          tool(CropAction.moveRight, Icons.east, l10n.cropButtonMoveRight, repeat: true),
                        ]),
                      ),
                    ],
                  ),
                  if (fit == null)
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(onPressed: act(CropAction.centre), child: Text(l10n.cropButtonCentre)),
                        TextButton(onPressed: act(CropAction.reset), child: Text(l10n.cropButtonReset)),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // The print slot beside the flash key: the exact result, then go.
          Row(
            spacing: 16,
            children: [
              if (s != null)
                ExcludeSemantics(
                  child: CropPrint(preview: preview, info: s.info, target: s.target, crop: s.crop, longSide: 56, fit: s.fit),
                ),
              Expanded(
                child: FilledButton(onPressed: onContinue, child: Text(l10n.cropButtonContinue)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// FEAT-008 FR-30 (design.md): two segments with text, icon and hint; the check
/// mark shows the selected one, so the state is never colour alone; 48 dp tall.
class _ModeControl extends StatelessWidget {
  const _ModeControl({required this.mode, required this.l10n, required this.onMode});
  final FitMode mode;
  final AppLocalizations l10n;
  final void Function(FitMode) onMode;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: l10n.fitModeGroupLabel,
        child: SegmentedButton<FitMode>(
          expandedInsets: EdgeInsets.zero,
          segments: [
            ButtonSegment(
              value: FitMode.fill,
              icon: const Icon(Icons.crop),
              label: Text(l10n.fitModeFill),
              tooltip: l10n.fitModeFillHint,
            ),
            ButtonSegment(
              value: FitMode.fit,
              icon: const Icon(Icons.fit_screen),
              label: Text(l10n.fitModeFit),
              tooltip: l10n.fitModeFitHint,
            ),
          ],
          selected: {mode},
          showSelectedIcon: true,
          onSelectionChanged: (s) => onMode(s.single),
          style: SegmentedButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: Booth.text,
            selectedForegroundColor: Booth.onKey,
            selectedBackgroundColor: Booth.key,
            side: BorderSide(color: Booth.text.withValues(alpha: 0.6), width: 1.5),
          ),
        ),
      );
}

class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: children);
}

/// 48 dp tonal key with a tooltip and label; long-press repeats (FR-27).
class _ToolButton extends StatefulWidget {
  const _ToolButton({required this.icon, required this.label, required this.onPressed, this.repeat = false});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool repeat;

  @override
  State<_ToolButton> createState() => _ToolButtonState();
}

class _ToolButtonState extends State<_ToolButton> {
  Timer? _timer;

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A repeating key keeps long-press for itself: its tooltip shows on hover
    // or focus only, and the label still reaches TalkBack.
    final button = Tooltip(
      message: widget.label,
      triggerMode: widget.repeat ? TooltipTriggerMode.manual : TooltipTriggerMode.longPress,
      child: IconButton.filledTonal(
        onPressed: widget.onPressed,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Icon(widget.icon),
      ),
    );
    if (!widget.repeat || widget.onPressed == null) return button;
    return GestureDetector(
      onLongPressStart: (_) =>
          _timer = Timer.periodic(const Duration(milliseconds: 120), (_) => widget.onPressed?.call()),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: button,
    );
  }
}
