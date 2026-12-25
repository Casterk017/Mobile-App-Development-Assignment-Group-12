import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/report_evidence.dart';
import '../view_models/report_submission_view_model.dart';

class ReportEvidenceEditor extends StatelessWidget {
  const ReportEvidenceEditor({super.key, required this.vm});
  final ReportSubmissionViewModel vm;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.mediaPicker != null) ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (index, photo) in vm.photos.indexed)
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          photo.bytes,
                          fit: BoxFit.cover,
                          cacheWidth: 208,
                          semanticLabel: '${s.t('attachment')} ${index + 1}',
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: theme.colorScheme.surfaceContainerLow,
                            child: const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton.filledTonal(
                          key: ValueKey('remove-report-photo-$index'),
                          tooltip: '${s.t('removePhoto')} ${index + 1}',
                          onPressed: vm.busy
                              ? null
                              : () => vm.removePhoto(photo),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              if (vm.photos.length < ReportPhoto.maxPhotos)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 104,
                    maxWidth: 120,
                  ),
                  child: OutlinedButton(
                    key: const ValueKey('add-report-photos'),
                    onPressed: vm.busy ? null : vm.pickPhotos,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 24,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.t(vm.pickingPhotos ? 'photoPicking' : 'addPhotos'),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(s.t('photoRequirements'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 20),
        ],
        if (vm.locationSource != null) ...[
          OutlinedButton.icon(
            key: const ValueKey('capture-report-gps'),
            onPressed: vm.busy ? null : vm.captureLocation,
            icon: Icon(
              vm.reporterLocation == null
                  ? Icons.my_location
                  : Icons.location_on_outlined,
              size: 20,
            ),
            label: Text(
              s.t(
                vm.capturingLocation
                    ? 'gpsCapturing'
                    : vm.reporterLocation != null
                    ? 'designGpsAttached'
                    : 'captureGps',
              ),
            ),
          ),
          if (vm.reporterLocation case final location?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Tooltip(
                message:
                    '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
                child: Text(
                  '${s.t('designGpsAttached')} \u00b7 \u00b1${location.accuracy.round()} m',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
          if (vm.reporterLocation == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                s.t('reportGpsHint'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (vm.reporterLocation != null || vm.capturingLocation)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('remove-report-gps'),
                onPressed: vm.submitting ? null : vm.removeLocation,
                child: Text(s.t('removeGps')),
              ),
            ),
        ],
        if (vm.evidenceError case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              s.t(error),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }
}
