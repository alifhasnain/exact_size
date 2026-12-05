/// The explainer's Ads section (FEAT-025 FR-7 to FR-10, FR-27, FR-32; design.md section 3):
/// title, body, the Ad choices row, FEAT-026's Remove ads row and the privacy-policy link. The only file that uses
/// url_launcher, and only on a tap (FR-10).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/ad_free.dart';
import '../domain/consent_state.dart';
import 'ads_controller.dart';

/// FR-10, OQ-10: the hosted privacy policy. https only. Set by the Product Owner on 2026-12-05 before
/// the page was live; the release checklist (T22) blocks release until it serves the policy.
const adsPolicyUrl = 'https://www.trinomiallabs.com/exact-size-privacy-policy';

/// Opens [url] in the browser; replaceable in tests. False when no app can open it.
typedef UrlOpener = Future<bool> Function(Uri url);
final adsUrlOpenerProvider = Provider<UrlOpener>((ref) => (url) => launchUrl(url, mode: LaunchMode.externalApplication));

class AdsSection extends ConsumerWidget {
  const AdsSection({super.key, required this.textColor, this.onRemoveAds});

  /// The explainer's text colour (Booth), so the section reads as one more part.
  final Color textColor;

  /// FEAT-026 FR-17: opens the Remove-ads screen. A callback, so this folder imports nothing from
  /// `ad_free`; the explainer passes it. No row without it.
  final VoidCallback? onRemoveAds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final status = ref.watch(adsControllerProvider);
    final outline = Theme.of(context).colorScheme.outline.withValues(alpha: 0.24);
    final body = text.bodyLarge?.copyWith(color: textColor, height: 1.4);

    void neutral() => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l.adsChoicesUnavailable),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ));

    Future<void> choices() async {
      if (status.entitlement == AdFreeState.unknown) return neutral();
      final r = await ref.read(adsControllerProvider.notifier).openAdChoices();
      if (r == AdChoicesResult.failed && context.mounted) neutral();
    }

    Future<void> policy() async {
      bool opened;
      try {
        opened = await ref.read(adsUrlOpenerProvider)(Uri.parse(adsPolicyUrl));
      } on Object {
        opened = false;
      }
      if (!opened && context.mounted) neutral(); // CR-3
    }

    final adFree = status.entitlement == AdFreeState.adFree;
    final notNeeded = !adFree &&
        status.entitlement == AdFreeState.notAdFree &&
        status.consent == ConsentState.notRequired &&
        !status.optionsRequired;
    final tappable = !adFree && !notNeeded;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 32),
        Divider(height: 1, thickness: 1, color: outline),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(l.privacyAdsTitle, style: text.titleMedium?.copyWith(color: textColor, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 8),
        Text(l.privacyAds, style: body),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: InkWell(
            onTap: tappable ? choices : null,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                ExcludeSemantics(child: Icon(Icons.tune, color: textColor)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(adFree ? l.adsRemoved : l.adsChoices, style: body),
                      if (notNeeded) Text(l.adsChoicesNotNeeded, style: text.bodyMedium?.copyWith(color: textColor)),
                    ],
                  ),
                ),
                if (tappable) ExcludeSemantics(child: Icon(Icons.chevron_right, color: textColor)),
              ]),
            ),
          ),
        ),
        // FEAT-026 FR-17 (design.md section 2): the only way to the purchase, below Ad choices, while not ad-free.
        if (onRemoveAds case final open? when !adFree)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: InkWell(
              onTap: open,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  ExcludeSemantics(child: Icon(Icons.shopping_bag_outlined, color: textColor)),
                  const SizedBox(width: 16),
                  Expanded(child: Text(l.adFreeRow, style: body)),
                  ExcludeSemantics(child: Icon(Icons.chevron_right, color: textColor)),
                ]),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: policy,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(l.adsPolicyLink),
          ),
        ),
      ],
    );
  }
}
