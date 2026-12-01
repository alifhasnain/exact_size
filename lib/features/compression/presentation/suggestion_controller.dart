import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/compression_result.dart';
import '../domain/suggestions.dart';

/// Tried list for one photo and spec (FEAT-015 FR-15, tech section 5).
final class SuggestionState {
  const SuggestionState({this.tried = const {}, this.switches = 0, this.switching = false});

  /// (format, fit) combinations already run for this photo and spec.
  final Set<Tried> tried;

  /// Suggestion switches taken in this chain; at most [maxSwitches].
  final int switches;

  /// A switch run is starting; further taps are ignored (FR-24).
  final bool switching;
}

final suggestionControllerProvider =
    NotifierProvider<SuggestionController, SuggestionState>(SuggestionController.new);

/// Memory only: nothing here is stored, written or logged. Cleared on edit
/// target, choose another photo, start over, target-route pop and crop end;
/// kept on Back to crop and Try Fill (same photo and spec, OQ-T4).
class SuggestionController extends Notifier<SuggestionState> {
  @override
  SuggestionState build() => const SuggestionState();

  /// Records a run that was made with [format] and [fit].
  void markTried(OutputFormat format, {required bool fit}) => state = SuggestionState(
      tried: {...state.tried, (format: format, fit: fit)}, switches: state.switches, switching: state.switching);

  /// Starts a suggestion switch once. Returns false (and does nothing) while
  /// another switch is starting or the chain is at [maxSwitches].
  bool beginSwitch() {
    if (state.switching || state.switches >= maxSwitches) return false;
    state = SuggestionState(tried: state.tried, switches: state.switches + 1, switching: true);
    return true;
  }

  /// The switch run has started (or failed to start).
  void endSwitch() => state = SuggestionState(tried: state.tried, switches: state.switches);

  void clear() => state = const SuggestionState();
}
