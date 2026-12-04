import 'dart:convert';
import 'dart:io';

import 'package:exact_size/features/presets/data/preset_asset_source.dart';
import 'package:exact_size/features/presets/domain/preset_types.dart';
import 'package:exact_size/features/presets/presentation/preset_providers.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:exact_size/features/target/presentation/target_form_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Serves one string as the preset asset.
class _Bundle extends CachingAssetBundle {
  _Bundle(this.text);
  final String text;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode(text));
}

/// FEAT-008-T18 (FR-20, AC-5.2): the shared applied-spec lookup and the
/// background-rule flag the target step hands to the crop step. The fixture's
/// Test Form A photo spec carries `background`; Test Form B's does not.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixture = File('test/presets/fixtures/test_library.json').readAsStringSync();

  Future<(ProviderContainer, List<PresetForm>)> loaded() async {
    final c = ProviderContainer(overrides: [
      presetSourceProvider.overrideWithValue(PresetAssetSource(bundle: _Bundle(fixture), sink: (_) {})),
    ]);
    addTearDown(c.dispose);
    final forms = (await c.read(presetLibraryProvider.future)).forms;
    return (c, forms);
  }

  void apply(ProviderContainer c, List<PresetForm> forms, String id, SpecKind kind) {
    final spec = forms.firstWhere((f) => f.id == id).specs.firstWhere((s) => s.kind == kind);
    c.read(targetFormProvider.notifier).fill(spec.applyTo(c.read(targetFormProvider).input));
    c.read(appliedPresetProvider.notifier).apply(AppliedPreset(formId: id, kind: kind));
  }

  test('appliedSpec: null without a pick, the pair while the values match, null after an edit', () async {
    final (_, forms) = await loaded();
    const picked = AppliedPreset(formId: 'test-form-a', kind: SpecKind.photo);
    final spec = forms.first.specs.first;
    final input = spec.applyTo(const TargetInput());
    expect(appliedSpec(null, input, forms), isNull);
    expect(appliedSpec(picked, input, forms), (forms.first, spec));
    expect(appliedSpec(picked, input.copyWith(maxKb: '9999'), forms), isNull);
    expect(appliedSpec(const AppliedPreset(formId: 'missing', kind: SpecKind.photo), input, forms), isNull);
  });

  test('presetBackgroundRuleProvider follows the applied spec', () async {
    final (c, forms) = await loaded();
    expect(c.read(presetBackgroundRuleProvider), isFalse, reason: 'no preset');
    apply(c, forms, 'test-form-a', SpecKind.photo);
    expect(c.read(presetBackgroundRuleProvider), isTrue, reason: 'Test Form A photo has background');
    apply(c, forms, 'test-form-a', SpecKind.signature);
    expect(c.read(presetBackgroundRuleProvider), isFalse, reason: 'signature spec has none');
    apply(c, forms, 'test-form-b', SpecKind.photo);
    expect(c.read(presetBackgroundRuleProvider), isFalse, reason: 'content note only');
    apply(c, forms, 'test-form-a', SpecKind.photo);
    c.read(targetFormProvider.notifier).setText(TargetField.maxKb, '9999');
    expect(c.read(presetBackgroundRuleProvider), isFalse, reason: 'values edited: the preset no longer applies');
  });

  test('a library that is loading or failed gives no rule', () {
    final c = ProviderContainer(overrides: [
      presetSourceProvider.overrideWithValue(PresetAssetSource(bundle: _Bundle('{'), sink: (_) {})),
    ]);
    addTearDown(c.dispose);
    c.read(appliedPresetProvider.notifier).apply(const AppliedPreset(formId: 'test-form-a', kind: SpecKind.photo));
    expect(c.read(presetBackgroundRuleProvider), isFalse);
  });
}
