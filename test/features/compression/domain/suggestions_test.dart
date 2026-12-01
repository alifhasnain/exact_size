import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/compression/domain/suggestions.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-015-T05: the pure engine against the PRD section 5 catalog
/// (FR-1, FR-4, FR-6, FR-8 to FR-11, FR-14, FR-15, FR-25, NFR-8).
void main() {
  const reasons = [
    Reason.tooDegraded,
    Reason.aboveMax,
    Reason.noFit,
    Reason.belowMin,
    Reason.pngAboveMax,
    Reason.pngBelowMin,
    Reason.cancelled, // one non-size reason
  ];
  const jpegFit = (format: OutputFormat.jpeg, fit: true), jpegFill = (format: OutputFormat.jpeg, fit: false);
  const pngFill = (format: OutputFormat.png, fit: false);
  final triedSets = <Set<Tried>>[{}, {jpegFill}, {jpegFit}, {pngFill}, {jpegFill, jpegFit, pngFill}];

  test('every combination follows the catalog', () {
    var cases = 0;
    for (final reason in reasons) {
      for (final runFormat in OutputFormat.values) {
        for (final (fit, borders) in [(false, false), (true, false), (true, true)]) {
          for (final probe in JpegProbe.values) {
            for (final flattened in [false, true]) {
              for (final tried in triedSets) {
                for (final switches in [0, 1, 2]) {
                  cases++;
                  final i = SuggestionInput(
                      reason: reason,
                      runFormat: runFormat,
                      fit: fit,
                      fitWithBorders: borders,
                      probe: probe,
                      probeFlattened: flattened,
                      tried: tried,
                      switches: switches);
                  final out = suggest(i);
                  final kinds = out.items.map((e) => e.kind).toList();
                  final why = '$reason $runFormat fit=$fit borders=$borders $probe flat=$flattened tried=$tried sw=$switches';

                  // Order and cap.
                  expect(out.items.length, lessThanOrEqualTo(maxItems), reason: why);
                  final order = SuggestionKind.values;
                  for (var k = 1; k < kinds.length; k++) {
                    expect(order.indexOf(kinds[k - 1]) < order.indexOf(kinds[k]), isTrue, reason: why);
                  }

                  // Non-size reasons: nothing (FR-1).
                  if (reason == Reason.cancelled) {
                    expect(kinds, isEmpty, reason: why);
                    expect(out.noneLeft, isFalse, reason: why);
                    continue;
                  }

                  // JPEG switch (FR-5, FR-6, FR-11).
                  final jpegExpected = switches < maxSwitches &&
                      (reason == Reason.pngAboveMax || reason == Reason.pngBelowMin) &&
                      runFormat == OutputFormat.png &&
                      (probe == JpegProbe.fits || probe == JpegProbe.fitsLowQuality) &&
                      !tried.contains((format: OutputFormat.jpeg, fit: fit));
                  expect(kinds.contains(SuggestionKind.formatJpeg), jpegExpected, reason: why);
                  if (jpegExpected) {
                    final item = out.items.firstWhere((e) => e.kind == SuggestionKind.formatJpeg);
                    expect(item.transparencyLost, flattened, reason: 'FR-8 $why');
                    expect(item.lowerQuality, probe == JpegProbe.fitsLowQuality, reason: 'FR-9 $why');
                  }

                  // Fill (FR-10): only too small, Fit with borders, not tried.
                  final fillExpected = switches < maxSwitches &&
                      (reason == Reason.pngBelowMin || reason == Reason.belowMin) &&
                      fit &&
                      borders &&
                      !tried.contains((format: runFormat, fit: false));
                  expect(kinds.contains(SuggestionKind.modeFill), fillExpected, reason: why);

                  // Photo tip (FR-14).
                  final tipExpected =
                      reason == Reason.tooDegraded || reason == Reason.aboveMax || reason == Reason.pngAboveMax;
                  expect(kinds.contains(SuggestionKind.tipPhoto), tipExpected, reason: why);

                  // Chain exhausted (FR-15).
                  expect(out.noneLeft, switches > 0 && kinds.isEmpty, reason: why);

                  // No other switch at the cap.
                  if (switches >= maxSwitches) {
                    expect(kinds.where((k) => k != SuggestionKind.tipPhoto), isEmpty, reason: why);
                  }
                  // Caveats only on the JPEG item.
                  for (final e in out.items.where((e) => e.kind != SuggestionKind.formatJpeg)) {
                    expect((e.transparencyLost, e.lowerQuality), (false, false), reason: why);
                  }
                }
              }
            }
          }
        }
      }
    }
    expect(cases, 7 * 2 * 3 * 5 * 2 * 5 * 3);
  });

  test('catalog examples', () {
    List<SuggestionKind> k(SuggestionInput i) => suggest(i).items.map((e) => e.kind).toList();
    expect(k(const SuggestionInput(reason: Reason.pngAboveMax, runFormat: OutputFormat.png, probe: JpegProbe.fits)),
        [SuggestionKind.formatJpeg, SuggestionKind.tipPhoto]);
    expect(
        k(const SuggestionInput(
            reason: Reason.pngBelowMin,
            runFormat: OutputFormat.png,
            probe: JpegProbe.fits,
            fit: true,
            fitWithBorders: true)),
        [SuggestionKind.formatJpeg, SuggestionKind.modeFill]);
    expect(k(const SuggestionInput(reason: Reason.noFit, runFormat: OutputFormat.jpeg)), isEmpty);
    expect(k(const SuggestionInput(reason: Reason.belowMin, runFormat: OutputFormat.jpeg, fit: true)), isEmpty,
        reason: 'Fit without borders gets no Fill item');
    // PNG → JPEG fails again: the chain says it is out of options.
    final again = suggest(const SuggestionInput(
        reason: Reason.belowMin,
        runFormat: OutputFormat.jpeg,
        switches: 1,
        tried: {(format: OutputFormat.png, fit: false), (format: OutputFormat.jpeg, fit: false)}));
    expect(again.items, isEmpty);
    expect(again.noneLeft, isTrue);
  });

  test('only three kinds exist: no Fit, PNG or computed-size suggestion (FR-11, FR-25)', () {
    expect(SuggestionKind.values.map((e) => e.name), ['formatJpeg', 'modeFill', 'tipPhoto']);
  });
}
