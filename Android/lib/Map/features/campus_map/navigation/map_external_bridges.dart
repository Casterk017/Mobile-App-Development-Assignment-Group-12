import 'package:flutter/material.dart';

import '../data/models.dart';

/// The application supplies navigation; the Map feature does not import its UI.
class MapReportLocation {
  const MapReportLocation({
    required this.pinId,
    required this.blockName,
    required this.sectionTitle,
    required this.lat,
    required this.lng,
    this.details,
  });
  final String pinId, blockName, sectionTitle;
  final double lat, lng;
  final BlockPinModel? details;
}

class MapReportHost extends InheritedWidget {
  const MapReportHost({
    super.key,
    required super.child,
    this.onReport,
    this.reportChanges,
  });
  final void Function(MapReportLocation location)? onReport;
  final Listenable? reportChanges;
  static MapReportHost? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MapReportHost>();
  @override
  bool updateShouldNotify(MapReportHost oldWidget) =>
      oldWidget.onReport != onReport ||
      oldWidget.reportChanges != reportChanges;
}

class MapExternalBridges {
  /// The ONLY outbound bridge connecting this feature to the Make Report page.
  static void openMakeReport(
    BuildContext context, {
    required String pinId,
    required String blockName,
    required String sectionTitle,
    required double lat,
    required double lng,
    BlockPinModel? details,
  }) {
    final callback = MapReportHost.of(context)?.onReport;
    if (callback != null) {
      callback(
        MapReportLocation(
          pinId: pinId,
          blockName: blockName,
          sectionTitle: sectionTitle,
          lat: lat,
          lng: lng,
          details: details,
        ),
      );
      return;
    }
    // Preserve standalone behavior when the host has not connected reporting.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Opening Make Report Page...')),
    );
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Make Report (Placeholder)'),
          content: Text(
            'Pin ID: $pinId\n'
            'Block: $blockName\n'
            'Section: $sectionTitle\n'
            'Location: $lat, $lng',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}
