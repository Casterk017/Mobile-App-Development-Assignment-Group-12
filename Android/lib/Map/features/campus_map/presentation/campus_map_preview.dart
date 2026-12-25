import 'package:flutter/material.dart';

import '../../../../UserDashboard/app/locale_controller.dart';
import 'campus_map_view.dart';
import '../navigation/map_external_bridges.dart';
import 'map_controller.dart';

/// Home reads the same signed-in campus data without starting GPS tracking.
class CampusMapPreview extends StatefulWidget {
  const CampusMapPreview({super.key, this.controller, this.mapBuilder});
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
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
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
      return widget.mapBuilder?.call(_controller) ??
          CampusMapView(
            bounds: bounds,
            pins: _controller.pins,
            preview: true,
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
