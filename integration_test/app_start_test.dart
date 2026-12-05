import 'package:exact_size/di/injection.dart';
import 'package:exact_size/features/ad_free/data/ad_free_service.dart';
import 'package:exact_size/features/ads/domain/ad_free.dart';
import 'package:exact_size/features/compression/data/compression_service.dart';
import 'package:exact_size/features/compression/data/temp_files.dart';
import 'package:exact_size/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// FEAT-004-T20 on the device: main() resolves the get_it container (the
/// cache folder comes from path_provider) and the app starts.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts with the DI container ready', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(find.text('ExactSize'), findsOneWidget);
    expect(getIt<CompressionService>(), isNotNull);
    expect(getIt<TempFiles>().dir.path, contains('exactsize_out'));
    // FEAT-026-T08 (FR-3, NFR-1): the ad-free state leaves `unknown` within 10 s of start, after the
    // first frame; without Play (CI API 28) it becomes notAdFree without a crash.
    final adFree = getIt<AdFreeService>();
    for (var i = 0; i < 24 && adFree.current == AdFreeState.unknown; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await tester.pump();
    }
    expect(adFree.current, isNot(AdFreeState.unknown));
  });
}
