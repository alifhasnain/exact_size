import 'package:exact_size/features/compression/domain/compression_result.dart';
import 'package:exact_size/features/presets/domain/preset_types.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEAT-010-T02: a spec's DPI fills the field and its note follows the field (FR-5, FR-7, FR-8).
void main() {
  const withDpi = PresetSpec(
    kind: SpecKind.photo,
    width: 200,
    height: 230,
    minKb: 20,
    maxKb: 50,
    format: OutputFormat.jpeg,
    notCovered: [DpiNote(200), BackgroundNote()],
  );
  const without = PresetSpec(kind: SpecKind.signature, width: 140, height: 60, maxKb: 20, format: OutputFormat.png);
  const kbOnly = PresetSpec(kind: SpecKind.photo, maxKb: 100, format: OutputFormat.jpeg, notCovered: [DpiNote(300)]);

  test('dpi is the first DPI note, or null', () {
    expect(withDpi.dpi, 200);
    expect(without.dpi, isNull);
    expect(kbOnly.dpi, 300);
  });

  test('applyTo sets the DPI, empties it for a spec without one, and sets it on a KB-only spec (FR-5, FR-7)', () {
    final a = withDpi.applyTo(const TargetInput(dpi: '600'));
    expect(a.dpi, '200');
    expect(without.applyTo(a).dpi, '');
    final k = kbOnly.applyTo(const TargetInput(width: '300', height: '400', dpi: '72'));
    expect((k.width, k.height, k.dpi), ('300', '400', '300'));
  });

  test('notesFor keeps the DPI note only while the field holds the form DPI (FR-8)', () {
    final a = withDpi.applyTo(const TargetInput());
    expect(withDpi.notesFor(a), [const DpiNote(200), const BackgroundNote()]);
    expect(withDpi.notesFor(a.copyWith(dpi: '٢٠٠')), contains(const DpiNote(200)));
    for (final d in ['', '201', '200.0', 'x']) {
      expect(withDpi.notesFor(a.copyWith(dpi: d)), [const BackgroundNote()], reason: d);
    }
    expect(without.notesFor(const TargetInput(dpi: '200')), isEmpty);
  });

  test('matches ignores the DPI, so clearing it keeps the applied form (FR-8)', () {
    final a = withDpi.applyTo(const TargetInput());
    expect(withDpi.matches(a.copyWith(dpi: '')), isTrue);
    expect(withDpi.matches(a.copyWith(dpi: '999')), isTrue);
  });
}
