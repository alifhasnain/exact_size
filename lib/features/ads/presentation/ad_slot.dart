/// The one ad slot (FEAT-025 FR-14, FR-16 to FR-20; design.md section 2). Zero size until a
/// banner has loaded; one load per visit; the banner is released the moment the slot is no longer
/// active, current, resumed or allowed.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../data/ads_outcome_log.dart';
import '../data/ads_platform.dart';
import '../domain/ad_placement.dart';
import 'ads_controller.dart';

class AdSlot extends ConsumerStatefulWidget {
  const AdSlot({super.key, required this.placement, required this.active});

  final AdPlacement placement;

  /// The screen is idle and may show an ad (for pick: no pick is opening).
  final bool active;

  @override
  ConsumerState<AdSlot> createState() => _AdSlotState();
}

class _AdSlotState extends ConsumerState<AdSlot> with WidgetsBindingObserver {
  LoadedBanner? _banner;
  bool _resumed = true;
  bool _routeCurrent = true;
  bool _visitActive = false;
  bool _requestedThisVisit = false;
  int _token = 0; // a load that finishes after its visit ended is dropped
  late final AdsController _ctl = ref.read(adsControllerProvider.notifier);

  bool get _effective => widget.active && _resumed && _routeCurrent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
    // FR-29: ads start only after the pick screen's first frame; nothing awaits them.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ctl.start();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _sync();
  }

  @override
  void didUpdateWidget(AdSlot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didChangeMetrics() {
    if (_banner != null && mounted) setState(() {}); // keyboard shown or hidden
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_visitActive) _ctl.placementActive(false);
    _release(rebuild: false);
    super.dispose();
  }

  /// Starts or ends a visit when the effective activity changes.
  void _sync() {
    final now = _effective;
    if (now == _visitActive) return;
    _visitActive = now;
    _ctl.placementActive(now);
    if (now) {
      _requestedThisVisit = false;
      _loadAfterFrame();
    } else {
      _release();
    }
  }

  /// A post-frame callback alone waits for a frame that an idle screen never draws (SDK ready
  /// after the pick screen settled, G2 on the real phone): ask for one.
  void _loadAfterFrame() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => _maybeLoad())
    ..ensureVisualUpdate();

  Future<void> _maybeLoad() async {
    if (!mounted || !_visitActive || _requestedThisVisit || _banner != null) return;
    // No LayoutBuilder (the pick column measures intrinsic height): the collapsed slot still gets
    // the column's full width when stretched; otherwise fall back to the screen width.
    final measured = context.size?.width ?? 0;
    final width = measured > 0 ? measured : MediaQuery.sizeOf(context).width;
    final ctl = ref.read(adsControllerProvider.notifier);
    if (!ctl.mayRequest(widget.placement, placementActive: true)) return;
    _requestedThisVisit = true; // FR-18: one request per visit
    ctl.markRequested(widget.placement);
    final token = ++_token;
    final banner = await ref.read(adsPlatformProvider).loadBanner(width.floor());
    if (!mounted || token != _token || !_visitActive || !ctl.mayRequest(widget.placement, placementActive: true, ignoreCoolDown: true)) {
      banner?.dispose(); // FR-20: a late load is attached nowhere
      return;
    }
    ref.read(adsLogProvider).log(banner == null ? AdsOutcome.loadFailed : AdsOutcome.loadOk);
    if (banner != null) setState(() => _banner = banner);
  }

  void _release({bool rebuild = true}) {
    _token++;
    final b = _banner;
    _banner = null;
    b?.dispose();
    if (b != null && rebuild && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // A status change (ad-free, withdrawal) closes the gate: release at once (FR-8, FR-28).
    ref.listen(adsControllerProvider, (_, _) {
      final ctl = ref.read(adsControllerProvider.notifier);
      if (_banner != null && !ctl.mayRequest(widget.placement, placementActive: true, ignoreCoolDown: true)) {
        _release();
      } else if (_banner == null && _visitActive) {
        _loadAfterFrame();
      }
    });
    final banner = _banner;
    // The window inset, not MediaQuery: a Scaffold body never sees the keyboard inset (AC-2.3).
    if (banner == null || View.of(context).viewInsets.bottom > 0) return const SizedBox.shrink();
    final outline = Theme.of(context).colorScheme.outline.withValues(alpha: 0.24);
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).adsSlotLabel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: outline),
          const SizedBox(height: 8),
          Center(
            child: SizedBox.fromSize(size: banner.size, child: banner.view),
          ),
        ],
      ),
    );
  }
}
