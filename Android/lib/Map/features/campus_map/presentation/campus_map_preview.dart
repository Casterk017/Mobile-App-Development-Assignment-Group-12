import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../UserDashboard/features/dashboard/view_models/home_location_controller.dart';

import '../../../../UserDashboard/app/locale_controller.dart';
import 'campus_map_view.dart';
import '../navigation/map_external_bridges.dart';
import 'map_controller.dart';

/// Home uses a single navigation fix; it never starts continuous GPS tracking.
class CampusMapPreview extends StatefulWidget {
  const CampusMapPreview({
    super.key,
    this.controller,
    this.mapBuilder,
    this.homeLocation,
  });
  final HomeLocationController? homeLocation;
  final MapController? controller;
  final Widget Function(MapController controller)? mapBuilder;
  @override
  State<CampusMapPreview> createState() => _CampusMapPreviewState();
}

class _CampusMapPreviewState extends State<CampusMapPreview> {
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
    _controller = widget.controller ?? MapController(autoStart: false);
    _controller.addListener(_changed);
    _controller.refresh();
    widget.homeLocation?.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.homeLocation?.start());
    });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.homeLocation?.removeListener(_changed);
    _reportChanges?.removeListener(_reportsChanged);
    _controller.removeListener(_changed);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final bounds = _controller.bounds;
    if (_controller.hasData && bounds != null) {
      final location = widget.homeLocation;
      final position = location?.position;
      final inside = position != null && bounds.contains(position);
      final notice = location?.status == HomeLocationStatus.denied
          ? 'homeLocationDenied'
          : location?.status == HomeLocationStatus.unavailable
          ? 'homeLocationDenied'
          : location?.status == HomeLocationStatus.ready && !inside
          ? 'homeLocationOutside'
          : null;
      final map =
          widget.mapBuilder?.call(_controller) ??
          CampusMapView(
            bounds: bounds,
            pins: _controller.pins,
            preview: true,
            initialFocus: inside ? position : null,
            onPinTap: (id) {
              final matches = _controller.pins.where((pin) => pin.id == id);
              if (matches.isEmpty) return;
              final pin = matches.first;
              MapExternalBridges.openMakeReport(
                context,
                pinId: pin.id,
                blockName: pin.blockName,
                sectionTitle: pin.sectionTitle,
                lat: pin.lat,
                lng: pin.lng,
                details: pin,
              );
            },
          );
      return Column(
        children: [
          Expanded(child: map),
          if (notice != null)
            _HomeLocationNotice(key: ValueKey(notice), text: s.t(notice)),
        ],
      );
    }
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 64, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_controller.isLoading)
                const CircularProgressIndicator()
              else
                const Icon(Icons.map_outlined, size: 32),
              const SizedBox(height: 12),
              Text(
                s.t(_controller.isLoading ? 'mapLoading' : 'mapLoadFailed'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps its five-second lifetime across map refreshes and theme rebuilds.
class _HomeLocationNotice extends StatefulWidget {
  const _HomeLocationNotice({super.key, required this.text});
  final String text;

  @override
  State<_HomeLocationNotice> createState() => _HomeLocationNoticeState();
}

class _HomeLocationNoticeState extends State<_HomeLocationNotice> {
  late final Timer _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final foreground = theme.brightness == Brightness.dark
        ? const Color(0xFFE5F1EB)
        : const Color(0xFF17231F);
    return Material(
      key: const ValueKey('home-location-notice'),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 18, color: foreground),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  widget.text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
