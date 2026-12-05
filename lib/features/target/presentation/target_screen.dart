import 'dart:async';

import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/booth.dart';
import '../../compression/domain/compression_result.dart';
import '../../crop/domain/crop_types.dart';
import '../../presets/presentation/preset_row.dart';
import '../domain/number_text.dart';
import '../domain/target_hints.dart';
import '../domain/target_input.dart';
import '../domain/target_spec.dart';
import 'target_form_controller.dart';
import 'target_messages.dart';

/// The target step (FEAT-005; G1 design t09/target_screen_design.md, the
/// booth "order slip"): width, height, KB range and format for the photo
/// described by [info]. Continue hands a valid [TargetSpec] to [onContinue].
/// Values live in [targetFormProvider] for the session only (FR-10).
class TargetScreen extends ConsumerStatefulWidget {
  const TargetScreen({super.key, required this.info, required this.onContinue});

  /// Only the size and EXIF orientation are read: no pixels, no handle (tech section 7).
  final SourceInfo info;
  final void Function(TargetSpec spec) onContinue;

  /// Number fields in focus (and Next) order: W, H, Min, Max (FR-3, FR-8).
  static const fields = [TargetField.width, TargetField.height, TargetField.minKb, TargetField.maxKb];

  /// Every text field: [fields], then FEAT-010's optional DPI, outside the Next chain (OQ-T2).
  static const textFields = [...fields, TargetField.dpi];

  @override
  ConsumerState<TargetScreen> createState() => _TargetScreenState();
}

class _TargetScreenState extends ConsumerState<TargetScreen> {
  late final Map<TargetField, TextEditingController> _text;
  final _focus = {for (final f in TargetScreen.textFields) f: FocusNode()};

  /// FEAT-010 design note: the user opened "More options".
  bool _moreOpen = false;

  @override
  void initState() {
    super.initState();
    final input = ref.read(targetFormProvider).input;
    _text = {for (final f in TargetScreen.textFields) f: TextEditingController(text: input.text(f))};
    for (final f in TargetScreen.textFields) {
      _focus[f]!.addListener(() {
        if (!_focus[f]!.hasFocus) _leave(f);
      });
    }
    // A new photo keeps the values and hides old errors (FR-10). Providers may not change during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(targetFormProvider.notifier).startForPhoto();
    });
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    for (final n in _focus.values) {
      n.dispose();
    }
    super.dispose();
  }

  TargetFormController get _form => ref.read(targetFormProvider.notifier);

  /// Shows the cleaned text (FR-4, AC-5.1) and lets the field show its error (FR-7).
  void _clean(TargetField f) {
    final c = _text[f]!;
    final cleaned = cleanNumberText(c.text);
    if (cleaned != c.text) {
      c.value = TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: cleaned.length),
      );
    }
    _form.setText(f, cleaned);
  }

  void _leave(TargetField f) {
    if (!mounted) return;
    _clean(f);
    _form.reveal(f);
  }

  void _next(TargetField f) {
    final i = TargetScreen.fields.indexOf(f);
    if (i + 1 < TargetScreen.fields.length) {
      _focus[TargetScreen.fields[i + 1]]!.requestFocus();
    } else {
      _focus[f]!.unfocus();
    }
  }

  /// A preset filled every field (FEAT-011 FR-11): show the values in the text fields.
  void _copyFromForm() {
    final input = ref.read(targetFormProvider).input;
    for (final f in TargetScreen.textFields) {
      _text[f]!.text = input.text(f);
    }
  }

  void _usePhotoSize() {
    _form.usePhotoSize(widget.info);
    final input = ref.read(targetFormProvider).input;
    _text[TargetField.width]!.text = input.width;
    _text[TargetField.height]!.text = input.height;
  }

  void _continue() {
    TargetScreen.textFields.forEach(_clean);
    switch (ref.read(targetFormProvider).result) {
      case TargetInputValid(:final spec):
        widget.onContinue(spec);
      case TargetInputInvalid(:final firstField, :final errors):
        _form.revealAll();
        // The DPI section opens in the next frame (its error is now visible); focus it after that.
        if (firstField == TargetField.dpi) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _focus[TargetField.dpi]!.requestFocus();
          });
        } else {
          _focus[firstField]?.requestFocus();
        }
        // Only the first message is announced (NFR-2); the others are read with their fields.
        final text = TargetMessages(AppLocalizations.of(context)).error(errors[firstField]!);
        unawaited(SemanticsService.sendAnnouncement(View.of(context), text, Directionality.of(context)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = TargetMessages(l);
    final state = ref.watch(targetFormProvider);
    final errors = state.visibleErrors;
    int? whole(String t) => switch (readNumber(cleanNumberText(t))) {
      Whole(:final value) => value,
      _ => null,
    };
    final w = whole(state.input.width), h = whole(state.input.height);
    // FEAT-010 design note: a value or an error that changes the file is never folded away.
    final dpiHeld = state.input.dpi.isNotEmpty || errors.containsKey(TargetField.dpi);
    // Once opened by a value it stays open, so clearing the field never folds it under the cursor.
    if (dpiHeld) _moreOpen = true;
    final moreOpen = _moreOpen;
    final hints = targetHints(widget.info, width: w, height: h);
    final booth = Booth.theme(Theme.of(context));
    // The base text theme is the light app's; on the booth every text is light (WCAG AA pairs).
    final theme = booth.copyWith(
      textTheme: booth.textTheme.apply(bodyColor: Booth.text, displayColor: Booth.text),
    );

    Widget textField(TargetField f, String label, String? unit, {String? helper}) => TextField(
      controller: _text[f],
      focusNode: _focus[f],
      keyboardType: TextInputType.number,
      textInputAction: f == TargetField.maxKb || f == TargetField.dpi ? TextInputAction.done : TextInputAction.next,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      autofillHints: null,
      inputFormatters: [LengthLimitingTextInputFormatter(32)],
      textDirection: TextDirection.ltr,
      // Digits stay LTR; in RTL they sit at the right edge so the unit (at the start, left) never touches them.
      textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: Booth.text,
        fontFamily: 'BarlowCondensed',
        fontWeight: FontWeight.w600,
        fontSize: 24,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        helperText: helper,
        helperMaxLines: 3,
        filled: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: (t) => _form.setText(f, t),
      onEditingComplete: () {}, // focus moves in onSubmitted only
      onSubmitted: (_) => _next(f),
    );

    // One TalkBack node per field: label, unit, optional (helper) or required, value and error (AC-6.2).
    // The visible error line is excluded from semantics so it is not read twice.
    Widget field(TargetField f, String label, String? unit, {String? helper}) => MergeSemantics(
      child: Semantics(
        isRequired: f != TargetField.minKb && f != TargetField.dpi,
        hint: switch (errors[f]) {
          null => null,
          final e => m.error(e),
        },
        child: textField(f, label, unit, helper: helper),
      ),
    );

    Widget error(TargetField f) => switch (errors[f]) {
      null => const SizedBox.shrink(),
      final e => ExcludeSemantics(child: _ErrorLine(m.error(e))),
    };

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                // Photo line (FR-12), then the FEAT-011 preset row (OQ-10), which brings its own gap.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(m.photoSize(hints), style: theme.textTheme.bodyLarge),
                        if (hints.canUsePhotoSize)
                          TextButton(onPressed: _usePhotoSize, child: Text(l.targetUsePhotoSize)),
                      ],
                    ),
                    PresetRow(onFilled: _copyFromForm),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Booth.plate, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      LayoutBuilder(
                        builder: (context, box) {
                          final w = field(TargetField.width, l.targetLabelWidth, l.targetUnitPx);
                          final h = field(TargetField.height, l.targetLabelHeight, l.targetUnitPx);
                          final narrow = box.maxWidth < 280 || MediaQuery.textScalerOf(context).scale(1) >= 1.5;
                          if (narrow) return Column(spacing: 12, children: [w, h]);
                          return Row(
                            spacing: 8,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: w),
                              const Padding(padding: EdgeInsets.only(top: 16), child: Text('×')),
                              Expanded(child: h),
                            ],
                          );
                        },
                      ),
                      error(TargetField.width),
                      error(TargetField.height),
                      field(TargetField.minKb, l.targetLabelMin, l.targetUnitKb, helper: l.targetOptional),
                      error(TargetField.minKb),
                      field(TargetField.maxKb, l.targetLabelMax, l.targetUnitKb),
                      error(TargetField.maxKb),
                      Text(l.targetFormatLabel, style: theme.textTheme.labelLarge),
                      SegmentedButton<OutputFormat>(
                        segments: const [
                          ButtonSegment(value: OutputFormat.jpeg, label: Text('JPEG')),
                          ButtonSegment(value: OutputFormat.png, label: Text('PNG')),
                        ],
                        selected: {state.input.format},
                        emptySelectionAllowed: false,
                        multiSelectionEnabled: false,
                        onSelectionChanged: (s) => _form.setFormat(s.single),
                      ),
                      error(TargetField.format),
                      _MoreOptions(
                        label: l.targetMoreOptions,
                        open: moreOpen,
                        onToggle: dpiHeld ? null : () => setState(() => _moreOpen = !_moreOpen),
                      ),
                      if (moreOpen) ...[
                        field(TargetField.dpi, l.targetLabelDpi, null, helper: l.targetDpiHelper),
                        error(TargetField.dpi),
                      ],
                    ],
                  ),
                ),
                // Non-blocking hints (FR-11, FR-13): never stop Continue.
                Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hints.enlarges && w != null && h != null)
                        BoothNotice(icon: Icons.info_outline, text: m.enlarged(Target(w, h))),
                      if (hints.verySmall) BoothNotice(icon: Icons.info_outline, text: m.verySmall),
                    ],
                  ),
                ),
                FilledButton(onPressed: _continue, child: Text(l.cropButtonContinue)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// FEAT-010 "More options" row: a toggle with its expanded state, or a plain header while the DPI
/// field holds a value or an error ([onToggle] null), so that value is never folded away.
class _MoreOptions extends StatelessWidget {
  const _MoreOptions({required this.label, required this.open, required this.onToggle});
  final String label;
  final bool open;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Booth.text));
    if (onToggle == null) {
      return Semantics(
        header: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(alignment: AlignmentDirectional.centerStart, child: text),
        ),
      );
    }
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 12,
            children: [
              Expanded(child: text),
              ExcludeSemantics(
                child: AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: still ? Duration.zero : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: const Icon(Icons.expand_more, color: Booth.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A field error: icon and text, never colour alone (G1 design).
class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      const Icon(Icons.error_outline, size: 20, color: Booth.text),
      Expanded(
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Booth.text)),
      ),
    ],
  );
}
