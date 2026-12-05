import 'dart:convert';
import 'dart:io';

import 'package:exact_size/app.dart';
import 'package:exact_size/features/crop/domain/crop_types.dart';
import 'package:exact_size/features/presets/data/preset_asset_source.dart';
import 'package:exact_size/features/presets/domain/preset_types.dart';
import 'package:exact_size/features/presets/presentation/preset_providers.dart';
import 'package:exact_size/features/target/domain/target_input.dart';
import 'package:exact_size/features/target/presentation/target_form_controller.dart';
import 'package:exact_size/features/target/presentation/target_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// FEAT-010-T06, gate G2 (manual, not in CI; tasks.md Design notes): the target step in each DPI
/// state, for one phone screenshot each. Build with `-t integration_test/dpi_demo.dart` (debug),
/// write the state name to `files/demo_state` with `adb shell run-as`, then restart the activity.
/// States: folded, preset, error. Synthetic data only; the shipped presets.json is not used.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  final f = File('${support.path}/demo_state');
  final name = f.existsSync() ? f.readAsStringSync().trim() : 'folded';

  final container = ProviderContainer(
    overrides: [presetSourceProvider.overrideWithValue(PresetAssetSource(bundle: _Bundle(_library), sink: (_) {}))],
  );
  final form = container.read(targetFormProvider.notifier);
  switch (name) {
    case 'preset':
      form.fill(const TargetInput(width: '200', height: '230', minKb: '20', maxKb: '50', dpi: '200'));
      container.read(appliedPresetProvider.notifier).apply(const AppliedPreset(formId: 'demo-form', kind: SpecKind.photo));
    case 'error':
      form.fill(const TargetInput(width: '300', height: '400', maxKb: '50', dpi: '1201'));
    default:
      form.fill(const TargetInput(width: '300', height: '400', maxKb: '50'));
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: ExactSizeApp(
        locale: const Locale('en'),
        home: TargetScreen(info: _info, onContinue: (_) {}),
      ),
    ),
  );
  // The screen hides old errors for a new photo after its first frame (FEAT-005 FR-10); show them after.
  if (name == 'error') {
    await Future<void>.delayed(const Duration(seconds: 2));
    form.revealAll();
  }
}

const _info = SourceInfo(
    rawWidth: 4000, rawHeight: 3000, mime: 'image/jpeg', exifOrientation: 1, isAnimated: false, hasAlpha: false, decodePath: DecodePath.region);

class _Bundle extends CachingAssetBundle {
  _Bundle(this.text);
  final String text;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(utf8.encode(text));
}

const _library = '''
{
  "schema": 1,
  "forms": [
    {
      "id": "demo-form",
      "name": "Demo Form",
      "issuer": "Demo Issuer",
      "country": "ZZ",
      "category": "exam_admission",
      "aliases": [],
      "source": { "title": "Demo notice", "url": "https://notice.example.test/demo" },
      "lastChecked": "2026-12-01",
      "specs": [
        { "kind": "photo", "width": 200, "height": 230, "minKb": 20, "maxKb": 50, "format": "jpeg",
          "notCovered": [ { "code": "dpi", "dpi": 200 } ] }
      ]
    }
  ]
}
''';
