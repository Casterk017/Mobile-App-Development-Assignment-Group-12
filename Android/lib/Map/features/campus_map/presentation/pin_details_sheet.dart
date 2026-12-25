import 'package:flutter/material.dart';

import '../data/models.dart';
import '../../../../UserDashboard/app/locale_controller.dart';
import '../../../../UserDashboard/app/app_theme.dart';
import '../navigation/map_external_bridges.dart';
import 'pin_reports_dialog.dart';

class PinDetailsSheet extends StatelessWidget {
  const PinDetailsSheet({
    super.key,
    required this.pin,
    required this.reportCount,
    required this.reports,
    this.showActions = true,
  });
  final BlockPinModel pin;
  final bool showActions;
  final int reportCount;
  final List<PinReportSummary> reports;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pin.blockName,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          if (pin.sectionTitle.isNotEmpty)
            Text(
              pin.sectionTitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          if (pin.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: pin.imageUrls.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) => ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    pin.imageUrls[index],
                    width: 240,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 240,
                      color: theme.colorScheme.surfaceContainerLow,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (pin.description.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(pin.description),
          ],
          if (showActions) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const ValueKey('view-place-reports'),
              icon: const Icon(Icons.list_alt_outlined, size: 20),
              label: Text('${s.t('mapShowReports')} ($reportCount)'),
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                showCampusSheet<void>(
                  context: navigator.context,
                  title: '${s.t('reports')} ($reportCount)',
                  child: PinReportsDialog(reports: reports),
                  footer: FilledButton(
                    onPressed: () => navigator.pop(),
                    child: Text(s.t('close')),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const ValueKey('map-report-here'),
              icon: const Icon(Icons.edit_outlined, size: 20),
              label: Text(s.t('mapReport')),
              onPressed: () {
                Navigator.pop(context);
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
            ),
          ],
        ],
      ),
    );
  }
}
