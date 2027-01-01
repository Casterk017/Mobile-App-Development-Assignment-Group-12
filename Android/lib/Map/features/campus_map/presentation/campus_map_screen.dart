import 'package:flutter/material.dart';

import 'campus_map_view.dart';
import '../navigation/map_external_bridges.dart';

import '../../../../UserDashboard/app/locale_controller.dart';
import 'map_controller.dart';
import 'pin_details_sheet.dart';

class CampusMapScreen extends StatefulWidget {
  const CampusMapScreen({super.key, this.controller, this.mapBuilder});

  /// The route owns/disposes this controller. Optional seams avoid native GPS/map
  /// initialization in tests; the established CampusMapEntry remains unchanged.
  final MapController? controller;
  final Widget Function(BuildContext context, MapController controller)?
  mapBuilder;
  @override
  State<CampusMapScreen> createState() => _CampusMapScreenState();
}

class _CampusMapScreenState extends State<CampusMapScreen>
    with WidgetsBindingObserver {
  late final MapController _controller;
  Listenable? _reportChanges;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final changes = context
        .dependOnInheritedWidgetOfExactType<MapReportHost>()
        ?.reportChanges;
    if (changes == _reportChanges) return;
    _reportChanges?.removeListener(_reportsChanged);
    _reportChanges = changes;
    changes?.addListener(_reportsChanged);
  }

  void _reportsChanged() {
    _controller.refresh();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = widget.controller ?? MapController(autoStart: false);
    _controller.addListener(_changed);
    _controller.refresh();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.detached) {
      _controller.pauseLocation();
    } else {
      _controller.startLocation();
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.startLocation();
      _controller.refresh();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _controller.pauseLocation();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reportChanges?.removeListener(_reportsChanged);
    _controller.removeListener(_changed);
    _controller.dispose();
    super.dispose();
  }

  void _onPinTapped(String pinId) {
    final pins = _controller.pins.where((p) => p.id == pinId);
    if (pins.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      builder: (_) => AnimatedBuilder(
        animation: _controller,
        builder: (_, _) {
          final reports = _controller.getReportsForPin(pinId);
          return SingleChildScrollView(
            child: PinDetailsSheet(
              pin: pins.first,
              reportCount: reports.length,
              reportsAvailable: _controller.reportsAvailable,
              reports: reports,
            ),
          );
        },
      ),
    );
  }

  Widget _notice(
    String text, {
    String? action,
    VoidCallback? onAction,
    bool error = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: error ? scheme.errorContainer : scheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: error ? scheme.onErrorContainer : scheme.onSurface,
                ),
              ),
            ),
            if (action != null)
              TextButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    );
  }

  Widget? _locationNotice() {
    final s = CampusStrings.of(context);
    return switch (_controller.locationStatus) {
      CampusLocationStatus.checking => _notice(s.t('mapCheckingLocation')),
      CampusLocationStatus.serviceDisabled => _notice(
        s.t('mapLocationOff'),
        action: s.t('settings'),
        onAction: _controller.openLocationSettings,
      ),
      CampusLocationStatus.denied => _notice(
        s.t('mapLocationDenied'),
        action: s.t('retry'),
        onAction: _controller.startLocation,
      ),
      CampusLocationStatus.permanentlyDenied => _notice(
        s.t('mapLocationPermanent'),
        action: s.t('settings'),
        onAction: _controller.openLocationSettings,
      ),
      CampusLocationStatus.unavailable => _notice(
        s.t('mapLocationUnavailable'),
        action: s.t('retry'),
        onAction: _controller.startLocation,
      ),
      CampusLocationStatus.paused => _notice(s.t('mapLocationPaused')),
      CampusLocationStatus.live => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final bounds = _controller.bounds;
    final locationNotice = _locationNotice();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('campusMapTitle')),
        actions: [
          IconButton(
            key: const ValueKey('refresh-campus-map'),
            tooltip: s.t('refreshMap'),
            onPressed: _controller.isLoading ? null : _controller.refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: !_controller.hasData || bounds == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .45,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_controller.hasError)
                          _notice(
                            s.t('mapRefreshFailed'),
                            action: s.t('retry'),
                            onAction: _controller.refresh,
                            error: true,
                          ),
                        if (_controller.pins.isEmpty) _notice(s.t('mapNoPins')),
                        if (locationNotice != null) locationNotice,
                        if (_controller.isLoading)
                          const LinearProgressIndicator(),
                        if (_controller.pins.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          SafeArea(
                            top: false,
                            child: Container(
                              key: const ValueKey('map-select-pin-hint'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.location_on,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      s.t('mapSelectRedPin'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onPrimaryContainer,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
      body: !_controller.hasData || bounds == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_controller.isLoading) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(s.t('mapLoading')),
                    ] else ...[
                      const Icon(Icons.cloud_off_outlined, size: 36),
                      const SizedBox(height: 12),
                      Text(s.t('mapLoadFailed'), textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const ValueKey('retry-campus-map'),
                        onPressed: _controller.refresh,
                        child: Text(s.t('retry')),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : Stack(
              key: const ValueKey('full-campus-map-area'),
              children: [
                Positioned.fill(
                  child:
                      widget.mapBuilder?.call(context, _controller) ??
                      CampusMapView(
                        bounds: bounds,
                        pins: _controller.pins,
                        locationEnabled: _controller.locationEnabled,
                        onPinTap: _onPinTapped,
                      ),
                ),
              ],
            ),
    );
  }
}
