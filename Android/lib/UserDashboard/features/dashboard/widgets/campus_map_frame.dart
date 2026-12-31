import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';

/// The dashboard owns the frame; the map teammate owns everything inside it.
/// Builders receive finite layout constraints. No location logic lives here.
class CampusMapFrame extends StatelessWidget {
  const CampusMapFrame({
    super.key,
    this.map,
    this.mapBuilder,
    this.showHeading = true,
  }) : assert(map == null || mapBuilder == null);
  final Widget? map;
  final WidgetBuilder? mapBuilder;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeading)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    s.t('map'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (map == null && mapBuilder == null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      s.t('referencePreview'),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ClipRRect(
            borderRadius: showHeading
                ? BorderRadius.circular(12)
                : BorderRadius.zero,
            child:
                map ??
                (mapBuilder != null
                    ? Builder(builder: mapBuilder!)
                    : Container(
                        key: const ValueKey('campus-map-placeholder'),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 34,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  s.t('referenceMapTitle'),
                                  style: Theme.of(context).textTheme.titleSmall,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  s.t('referenceMapCaption'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )),
          ),
        ),
      ],
    );
  }
}
