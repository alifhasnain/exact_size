import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../ui/booth.dart';
import 'remove_ads_controller.dart';

/// FEAT-026 Remove-ads route (FR-17 to FR-20; design.md section 1): title, benefit, status, the one
/// amber Buy key with Google Play's price, Restore, then the payment and account notes. No ad, link,
/// image or field (FR-19, FR-20).
/// First-strong isolate and its end (U+2068, U+2069).
const _fsi = '\u{2068}';
const _pdi = '\u{2069}';

class RemoveAdsScreen extends ConsumerWidget {
  const RemoveAdsScreen({super.key});

  /// Same line length as the privacy explainer it is opened from.
  static const maxContentWidth = 560.0;

  /// The only way in (FR-18): called once, from the explainer's Ads section.
  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RemoveAdsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(removeAdsControllerProvider);
    final controller = ref.read(removeAdsControllerProvider.notifier);
    final status = _status(l, s);
    final showBuy = s.phase == RemoveAdsPhase.offer;
    final showRestore = s.phase != RemoveAdsPhase.done;
    return Theme(
      data: Booth.theme(Theme.of(context)),
      child: Builder(builder: (context) {
        final text = Theme.of(context).textTheme;
        final body = text.bodyLarge?.copyWith(color: Booth.text, height: 1.4);
        final note = text.bodyMedium?.copyWith(color: Booth.text);
        return Scaffold(
          appBar: AppBar(),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxContentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(l.adFreeTitle, style: text.headlineSmall?.copyWith(color: Booth.text)),
                      ),
                      const SizedBox(height: 8),
                      Text(l.adFreeBenefit, style: body),
                      // One live region, so each status change is announced once (NFR-6, AC-9.3).
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: status == null
                            ? const SizedBox.shrink()
                            : Padding(padding: const EdgeInsets.only(top: 24), child: _StatusLine(status.$1, status.$2)),
                      ),
                      if (showBuy) ...[
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: s.canBuy ? controller.buy : null,
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                          // First-strong isolate: Play's price keeps its own order in any language (NFR-7).
                          child: Text(l.adFreeBuy('$_fsi${s.price}$_pdi'), textAlign: TextAlign.center),
                        ),
                      ],
                      if (showRestore) ...[
                        SizedBox(height: showBuy ? 12 : 24),
                        BoothDialog.quiet(label: l.adFreeRestore, onPressed: s.canRestore ? controller.restore : null),
                      ],
                      const SizedBox(height: 32),
                      Divider(height: 1, thickness: 1, color: Booth.text.withValues(alpha: 0.24)),
                      const SizedBox(height: 16),
                      _NoteRow(Icons.payments_outlined, l.adFreePayNote, note),
                      const SizedBox(height: 12),
                      _NoteRow(Icons.account_circle_outlined, l.adFreeAccountNote, note),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  /// A one-off line after the user's action wins over the lasting state (design.md, States).
  static (Widget, String)? _status(AppLocalizations l, RemoveAdsState s) {
    const info = Icon(Icons.info_outline, size: 20, color: Booth.text);
    switch (s.notice) {
      case RemoveAdsNotice.restoreNone:
        return (info, l.adFreeRestoreNone);
      case RemoveAdsNotice.unavailable:
        return (info, l.adFreeUnavailable);
      case RemoveAdsNotice.error:
        return (info, l.adFreeError);
      case RemoveAdsNotice.none:
        break;
    }
    return switch (s.phase) {
      RemoveAdsPhase.checking => (
          const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Booth.text)),
          l.adFreeChecking,
        ),
      RemoveAdsPhase.offer => null,
      RemoveAdsPhase.pending => (const Icon(Icons.schedule, size: 20, color: Booth.text), l.adFreePending),
      RemoveAdsPhase.done => (const Icon(Icons.check_circle_outline, size: 20, color: Booth.text), l.adFreeDone),
      RemoveAdsPhase.unavailable => (info, l.adFreeUnavailable),
    };
  }
}

/// The booth notice line (icon plus text on the notice tone, never colour alone) with any leading widget.
class _StatusLine extends StatelessWidget {
  const _StatusLine(this.leading, this.text);
  final Widget leading;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: Booth.notice, borderRadius: BorderRadius.circular(12)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            ExcludeSemantics(child: leading),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Booth.text)),
            ),
          ],
        ),
      );
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.icon, this.text, this.style);
  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 20, color: Booth.text)),
          Expanded(child: Text(text, style: style)),
        ],
      );
}
