import 'package:flutter/material.dart';

import '../../../../../Map/features/campus_map/presentation/campus_map_preview.dart';
import '../../../app/locale_controller.dart';

/// Home map stays interactive; only the expand control opens the full map.
class CampusMapLauncher extends StatelessWidget {
  const CampusMapLauncher({super.key, required this.onOpen, this.preview});
  final VoidCallback onOpen;
  final Widget? preview;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      key: const ValueKey('campus-map-interactive'),
      fit: StackFit.expand,
      children: [
        preview ?? const CampusMapPreview(),
        Positioned(
          top: 8,
          right: 8,
          child: Material(
            color: scheme.surface,
            shape: CircleBorder(side: BorderSide(color: scheme.outlineVariant)),
            child: IconButton(
              key: const ValueKey('open-campus-map'),
              tooltip: CampusStrings.of(context).t('openCampusMap'),
              onPressed: onOpen,
              icon: Icon(Icons.open_in_full, color: scheme.primary, size: 19),
            ),
          ),
        ),
      ],
    );
  }
}
