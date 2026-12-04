import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'crop_orientation_determinism.dart' as crop_orientation;
import 'crop_renderer_matrix.dart' as crop_renderer;
import 'crop_screen_flow.dart' as crop_screen;
import 'crop_to_compression.dart' as crop_to_compression;
import 'fill_sha_rows.dart' as fill_sha;
import 'fit_24mp_row.dart' as fit_24mp;
import 'metadata_matrix.dart' as metadata;
import 'probe_perf_matrix.dart' as probe_perf;
import '../test_support/probe_truth_cases.dart' as probe_truth;
import 'preview_decoder_matrix.dart' as preview_decoder;
import 'source_probe_matrix.dart' as source_probe;

/// FEAT-002 data-layer checks that need pushed fixtures, in one app build:
///   DEVICE=[id] LARGE_DIR=[dir, optional] flutter drive \
///     --driver test_driver/push_fixtures_driver.dart \
///     --target integration_test/crop_data_matrix.dart -d [id]
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  group('source_probe', source_probe.main);
  group('preview_decoder', preview_decoder.main);
  group('crop_renderer', crop_renderer.main);
  group('crop_orientation', crop_orientation.main);
  group('crop_screen', crop_screen.main);
  group('crop_to_compression', crop_to_compression.main);
  group('metadata', metadata.main); // FEAT-018-T06
  group('truth', () => probe_truth.defineProbeTruthTests(prefix: 'truth: ')); // FEAT-015-T10
  group('probe', probe_perf.main); // FEAT-015-T12
  group('fill_sha', fill_sha.main); // FEAT-008-T03
  group('fit_24mp', fit_24mp.main); // FEAT-008-T19
}
