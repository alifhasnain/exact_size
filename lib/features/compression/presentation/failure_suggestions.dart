import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/booth.dart';
import '../domain/compression_result.dart';
import '../domain/suggestions.dart';
import 'compression_providers.dart';
import 'outcome_messages.dart';

/// The size reasons that get the FEAT-015 failure screen (FR-1).
const suggestionReasons = {
  Reason.tooDegraded,
  Reason.aboveMax,
  Reason.noFit,
  Reason.belowMin,
  Reason.pngAboveMax,
  Reason.pngBelowMin,
};

/// FEAT-015 failure screen body (design.md, FEAT-015-DESIGN): the message
/// first, then "Checking options" while the probe runs, then at most two
/// options, then Edit target, Choose another photo and Back.
class FailureSuggestions extends StatefulWidget {
  const FailureSuggestions({
    super.key,
    required this.done,
    required this.suggestions,
    required this.onEditTarget,
    required this.onChooseAnother,
    required this.onBack,
    this.onSwitchJpeg,
    this.onTryFill,
    this.switching = false,
  });

  /// A size failure; `done.result` is a [CompressionFailure].
  final CompressionDone done;
  final SuggestionSet suggestions;
  final VoidCallback onEditTarget, onChooseAnother, onBack;
  final VoidCallback? onSwitchJpeg, onTryFill;

  /// A switch run is starting: switch keys are disabled (FR-24).
  final bool switching;

  @override
  State<FailureSuggestions> createState() => _FailureSuggestionsState();
}

class _FailureSuggestionsState extends State<FailureSuggestions> {
  @override
  void didUpdateWidget(FailureSuggestions old) {
    super.didUpdateWidget(old);
    // FR-21: one polite announcement when the probe's items arrive; focus stays.
    final count = widget.suggestions.items.length;
    if (old.done.probing && !widget.done.probing && count > 0) {
      final l = AppLocalizations.of(context);
      SemanticsService.sendAnnouncement(View.of(context), OutcomeMessages(l).suggestionsReady(count), Directionality.of(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = OutcomeMessages(l);
    final text = Theme.of(context).textTheme;
    final done = widget.done;
    final f = done.result as CompressionFailure;
    final items = done.probing ? const <SuggestionItem>[] : widget.suggestions.items;
    final switches = items.where((i) => i.kind != SuggestionKind.tipPhoto).toList();
    final info = m.editTargetInfo(f.direction);

    Widget caveat(String s) => Text(s, style: text.bodySmall?.copyWith(color: Booth.text));

    /// A full-width key with its caveat lines, read as one button (AC-8.2).
    Widget keyWithLines({
      required String label,
      required List<String> lines,
      required VoidCallback? onPressed,
      required bool primary,
    }) {
      final button = primary
          ? FilledButton(onPressed: onPressed, child: Text(label, textAlign: TextAlign.center))
          : FilledButton.tonal(onPressed: onPressed, child: Text(label, textAlign: TextAlign.center));
      return Semantics(
        container: true,
        button: true,
        enabled: onPressed != null,
        label: [label, ...lines].join('\n'),
        onTap: onPressed,
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: button), ...lines.map(caveat)],
        ),
      );
    }

    Widget item(SuggestionItem i) {
      final (:label, :caveats) = m.suggestion(i);
      return switch (i.kind) {
        SuggestionKind.tipPhoto => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              const Icon(Icons.lightbulb_outline, size: 20, color: Booth.text),
              Expanded(child: Text(label, style: text.bodyMedium?.copyWith(color: Booth.text))),
            ],
          ),
        _ => keyWithLines(
            label: label,
            lines: caveats,
            primary: identical(i, switches.first),
            onPressed: widget.switching
                ? null
                : (i.kind == SuggestionKind.formatJpeg ? widget.onSwitchJpeg : widget.onTryFill),
          ),
      };
    }

    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        // 1. The message, announced first and never moved (FR-2, AC-1.4).
        Semantics(
          container: true,
          liveRegion: true,
          child: BoothNotice(icon: Icons.error_outline, text: m.failure(f, minKb: done.minKb, maxKb: done.maxKb).message),
        ),
        // 2. Checking options (FR-19); a still icon when motion is reduced.
        if (done.probing)
          Row(
            spacing: 12,
            children: [
              SizedBox.square(
                dimension: 16,
                child: reduceMotion
                    ? const Icon(Icons.hourglass_empty, size: 16, color: Booth.text)
                    : const CircularProgressIndicator(strokeWidth: 2, color: Booth.text),
              ),
              Expanded(child: Text(m.checkingOptions, style: text.bodyMedium?.copyWith(color: Booth.text))),
            ],
          ),
        // 3. Options, or the chain-used-up notice (FR-4, FR-15).
        if (items.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Booth.plate, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (n, i) in items.indexed) ...[
                  if (n > 0) const Divider(height: 33, thickness: 1, color: Color(0x33FBF1F1)),
                  item(i),
                ],
              ],
            ),
          )
        else if (!done.probing && widget.suggestions.noneLeft)
          BoothNotice(icon: Icons.info_outline, text: m.noneLeft),
        // 4. Fixed actions, enabled from the first frame (FR-2, FR-12).
        keyWithLines(
          label: m.editTarget,
          lines: [?info],
          primary: switches.isEmpty,
          onPressed: widget.onEditTarget,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: FilledButton.tonal(onPressed: widget.onChooseAnother, child: Text(l.cropButtonChooseAnother)),
        ),
        Center(
          child: TextButton(
            onPressed: widget.onBack,
            child: Text(MaterialLocalizations.of(context).backButtonTooltip),
          ),
        ),
      ],
    );
  }
}
