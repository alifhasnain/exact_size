import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/compression/data/compression_runner.dart' show CancelSignal;
import 'features/compression/data/native_pixel_buffer.dart';
import 'features/compression/domain/compression_result.dart' show CompressionFailure, OutputFormat, Reason;
import 'features/compression/domain/pixel_buffer.dart' show FitMode;
import 'features/compression/presentation/compression_providers.dart';
import 'features/compression/presentation/suggestion_controller.dart';
import 'features/crop/data/crop_renderer.dart';
import 'features/crop/data/preview_decoder.dart';
import 'features/crop/domain/crop_types.dart' show RenderOk;
import 'features/crop/presentation/crop_controller.dart';
import 'features/crop/presentation/crop_messages.dart';
import 'features/crop/presentation/crop_screen.dart';
import 'features/export/presentation/result_screen.dart';
import 'features/pick/domain/pick_types.dart';
import 'features/pick/presentation/pick_controller.dart';
import 'features/presets/presentation/preset_providers.dart';
import 'features/target/domain/target_spec.dart';
import 'features/target/presentation/target_screen.dart';
import 'l10n/app_localizations.dart';
import 'ui/booth.dart';

/// Pick → target step → crop → compression → result and export (FEAT-005 tech plan, OQ-4 photo first; FEAT-007 tech 4.5).

/// Seams for tests: the preview decode and the crop render.
final previewDecoderProvider = Provider<PreviewDecoder>((_) => const PreviewDecoder());
final cropRenderProvider = Provider<CropRenderFn>((_) => (request, cancel) => const CropRenderer().render(request, cancel: cancel));

/// Opens the target step for [image].
///
/// Leaving the target step is start-over (FEAT-001 FR-11): release the image
/// and end the crop session, but only while [image] is still current. A newer
/// pick or share closes this route with popUntil and must keep its own image
/// and camera file (R2, OQ-T5).
void openTargetStep(BuildContext context, PickedImage image) {
  Navigator.of(context).push(MaterialPageRoute<void>(settings: _targetRoute, builder: (_) => _TargetRoute(image)));
}

/// Marks the target step so FEAT-015's Edit target can pop back to it.
const _targetRoute = RouteSettings(name: 'target');

/// Opens crop for [image] at [spec] (called by the target step's Continue).
void openCropStep(BuildContext context, PickedImage image, TargetSpec spec, {bool backgroundRule = false}) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _CropStep(image, spec, backgroundRule)));
}

/// Start-over from inside the flow: release once, then back to the pick screen.
/// The target route's guard then sees no current image and releases nothing.
void _chooseAnother(BuildContext context, WidgetRef ref) {
  ref.read(suggestionControllerProvider.notifier).clear();
  ref.read(pickControllerProvider.notifier).release();
  ref.read(cropControllerProvider.notifier).end();
  Navigator.of(context).popUntil((route) => route.isFirst);
}

class _TargetRoute extends ConsumerWidget {
  const _TargetRoute(this.image);
  final PickedImage image;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop || !identical(ref.read(pickControllerProvider).current, image)) return;
        ref.read(suggestionControllerProvider.notifier).clear();
        ref.read(pickControllerProvider.notifier).release();
        ref.read(cropControllerProvider.notifier).end();
      },
      child: TargetScreen(
        info: image.info,
        onContinue: (spec) {
          ref.read(suggestionControllerProvider.notifier).clear(); // a new spec starts a new chain (FEAT-015 FR-15)
          openCropStep(context, image, spec, backgroundRule: ref.read(presetBackgroundRuleProvider));
        },
      ),
    );
  }
}

/// Decodes the preview (progress after 500 ms), then shows [CropScreen]. The
/// preview belongs to this route and is disposed with it.
class _CropStep extends ConsumerStatefulWidget {
  const _CropStep(this.image, this.spec, this.backgroundRule);
  final PickedImage image;
  final TargetSpec spec;
  final bool backgroundRule;

  @override
  ConsumerState<_CropStep> createState() => _CropStepState();
}

class _CropStepState extends ConsumerState<_CropStep> {
  PreviewResult? _result;
  var _showProgress = false;
  Timer? _progress;

  @override
  void initState() {
    super.initState();
    _progress = Timer(CropScreen.progressDelay, () => setState(() => _showProgress = true));
    ref.read(previewDecoderProvider).decode(widget.image.handle, widget.image.info).then((r) {
      if (!mounted) {
        if (r case PreviewOk(:final image)) image.dispose();
        return;
      }
      _progress?.cancel();
      setState(() => _result = r);
    });
  }

  @override
  void dispose() {
    _progress?.cancel();
    if (_result case PreviewOk(:final image)) image.dispose();
    super.dispose();
  }

  /// FEAT-015 FR-12: back to the target step with the typed values and the
  /// photo kept; popping the result route drops the failure.
  void _editTarget() {
    ref.read(suggestionControllerProvider.notifier).clear();
    Navigator.of(context).popUntil((route) => route.settings.name == _targetRoute.name);
  }

  /// FEAT-015 FR-6, FR-7, FR-24: render the same crop again and run it as a
  /// JPEG. One tap gives one run; the result screen shows the running branch.
  Future<void> _switchToJpeg() async {
    final failed = ref.read(compressionControllerProvider);
    final session = ref.read(cropControllerProvider);
    final tried = ref.read(suggestionControllerProvider.notifier);
    // A second tap in the same frame finds the switched run already going (AC-7.5).
    if (failed is! CompressionDone || failed.result is! CompressionFailure) return;
    if (session == null || !tried.beginSwitch()) return;
    final fit = session.mode == FitMode.fit;
    tried.markTried(widget.spec.format, fit: fit);
    final cancel = CancelSignal();
    final r = await ref.read(cropRenderProvider)(session.renderRequest(widget.image.handle), cancel);
    cancel.dispose();
    // Back or Edit target during the render dropped the failure: start nothing.
    if (!mounted || !identical(ref.read(compressionControllerProvider), failed)) {
      if (r case RenderOk(pixels: final NativePixelBuffer p)) p.free();
      tried.endSwitch();
      return;
    }
    // shortcut: a render error leaves the failure screen as it is (the same crop rendered once already).
    if (r case RenderOk(:final pixels)) {
      final run = ref
          .read(compressionControllerProvider.notifier)
          .start(widget.spec.request(pixels, format: OutputFormat.jpeg, formatSwitched: true, probe: false));
      tried.endSwitch();
      await run;
      if (!mounted) return;
      // A finished JPEG run counts as tried (FR-15); a cancelled one does not (AC-2.5).
      if (ref.read(compressionControllerProvider) case CompressionDone(:final result, formatSwitched: true)
          when !(result is CompressionFailure && result.reason == Reason.cancelled)) {
        tried.markTried(OutputFormat.jpeg, fit: fit);
      }
      return;
    }
    tried.endSwitch();
  }

  /// FEAT-015 FR-10, AC-4.2: back to the crop step with Fill selected and the
  /// Fill crop restored; nothing runs until Continue, and FEAT-008's
  /// confirmations still apply there. Counts as one switch (at most two).
  void _tryFill() {
    final failed = ref.read(compressionControllerProvider);
    final tried = ref.read(suggestionControllerProvider.notifier);
    if (failed is! CompressionDone || failed.result is! CompressionFailure) return;
    if (!tried.beginSwitch()) return; // a second tap in the same frame does nothing
    tried.markTried(failed.formatSwitched ? OutputFormat.jpeg : widget.spec.format, fit: true);
    final crop = ModalRoute.of(context);
    Navigator.of(context).popUntil((route) => route == crop);
    ref.read(cropControllerProvider.notifier).setMode(FitMode.fill);
    tried.endSwitch();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return switch (_result) {
      PreviewOk(:final image) => CropScreen(
          src: widget.image.handle,
          preview: image,
          info: widget.image.info,
          target: widget.spec.dimensions,
          backgroundRule: widget.backgroundRule,
          render: ref.read(cropRenderProvider),
          onContinue: (pixels) {
            // The buffer moves to FEAT-004 with the request (ADR-003); the flow never frees it.
            ref.read(compressionControllerProvider.notifier).start(widget.spec.request(pixels));
            Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ResultScreen(
                      spec: widget.spec,
                      onStartOver: () => _chooseAnother(context, ref),
                      onEditTarget: _editTarget,
                      onSwitchToJpeg: _switchToJpeg,
                      onTryFill: _tryFill,
                      fit: ref.read(cropControllerProvider)?.mode == FitMode.fit,
                    )));
          },
          onChooseAnother: () => _chooseAnother(context, ref),
        ),
      PreviewErr(:final reason) => _Booth(children: [
          BoothNotice(icon: Icons.error_outline, text: CropMessages(l).reason(reason)),
          FilledButton.tonal(onPressed: () => _chooseAnother(context, ref), child: Text(l.cropButtonChooseAnother)),
        ]),
      null => _Booth(children: [
          if (_showProgress) ...[
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            Text(l.pickOpening, textAlign: TextAlign.center),
          ],
        ]),
    };
  }
}

/// Booth shell for the crop step's decode states (G1 design).
class _Booth extends StatelessWidget {
  const _Booth({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Theme(
        data: Booth.theme(Theme.of(context)).copyWith(
          textTheme: Theme.of(context).textTheme.apply(bodyColor: Booth.text, displayColor: Booth.text),
        ),
        child: Scaffold(
          appBar: AppBar(),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Semantics(
                  liveRegion: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                ),
              ),
            ),
          ),
        ),
      );
}
