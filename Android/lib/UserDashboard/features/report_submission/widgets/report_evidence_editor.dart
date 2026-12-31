import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../data/report_device_evidence.dart';
import '../models/report_evidence.dart';
import '../view_models/report_submission_view_model.dart';

class ReportEvidenceEditor extends StatefulWidget {
  const ReportEvidenceEditor({super.key, required this.vm});
  final ReportSubmissionViewModel vm;
  @override
  State<ReportEvidenceEditor> createState() => _ReportEvidenceEditorState();
}

class _ReportEvidenceEditorState extends State<ReportEvidenceEditor> {
  ReportSubmissionViewModel get vm => widget.vm;
  bool _choosingSource = false;
  Future<void> _chooseSource(BuildContext context) async {
    if (_choosingSource || vm.busy || !vm.active) return;
    setState(() => _choosingSource = true);
    try {
      final s = CampusStrings.of(context);
      final source = await showCampusSheet<ReportPhotoSource>(
        context: context,
        title: s.t('addPhotos'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const ValueKey('report-photo-gallery'),
              leading: const CampusIconTile(Icons.photo_library_outlined),
              title: Text(s.t('photoChooseGallery')),
              onTap: () => Navigator.pop(context, ReportPhotoSource.gallery),
            ),
            ListTile(
              key: const ValueKey('report-photo-camera'),
              leading: const CampusIconTile(Icons.photo_camera_outlined),
              title: Text(s.t('photoTakeCamera')),
              onTap: () => Navigator.pop(context, ReportPhotoSource.camera),
            ),
          ],
        ),
        footer: OutlinedButton(
          key: const ValueKey('cancel-report-photo-source'),
          onPressed: () => Navigator.pop(context),
          child: Text(s.t('cancel')),
        ),
      );
      if (!context.mounted || source == null || !vm.active || vm.busy) return;
      FocusManager.instance.primaryFocus?.unfocus();
      await vm.pickPhotos(source: source);
    } finally {
      if (mounted) setState(() => _choosingSource = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final attached = vm.reporterLocation != null || vm.capturingLocation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.recoveredPhotos.isNotEmpty) ...[
          Text(s.t('photoRecoveredPrompt'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final photo in vm.recoveredPhotos)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    photo.bytes,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                    cacheWidth: 112,
                    errorBuilder: (_, _, _) => const SizedBox(
                      width: 56,
                      height: 56,
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                key: const ValueKey('accept-recovered-report-photos'),
                onPressed: vm.busy ? null : vm.acceptRecoveredPhotos,
                child: Text(s.t('photoAttachRecovered')),
              ),
              TextButton(
                key: const ValueKey('discard-recovered-report-photos'),
                onPressed: vm.busy ? null : vm.discardRecoveredPhotos,
                child: Text(s.t('discardChanges')),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (vm.mediaPicker != null) ...[
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final (index, photo) in vm.photos.indexed)
                SizedBox(
                  width: 86,
                  height: 72,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          photo.bytes,
                          fit: BoxFit.cover,
                          cacheWidth: 172,
                          semanticLabel: '${s.t('attachment')} ${index + 1}',
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: theme.colorScheme.surfaceContainerLow,
                            child: const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -4,
                        right: -4,
                        child: IconButton.filledTonal(
                          key: ValueKey('remove-report-photo-$index'),
                          tooltip: '${s.t('removePhoto')} ${index + 1}',
                          onPressed: vm.busy
                              ? null
                              : () => vm.removePhoto(photo),
                          padding: const EdgeInsets.all(6),
                          icon: const Icon(Icons.close, size: 15),
                        ),
                      ),
                    ],
                  ),
                ),
              if (vm.photos.length < ReportPhoto.maxPhotos)
                CustomPaint(
                  foregroundPainter: _PhotoTileBorder(
                    theme.colorScheme.outline,
                  ),
                  child: SizedBox(
                    width: largeText ? 140 : 100,
                    child: OutlinedButton(
                      key: const ValueKey('add-report-photos'),
                      onPressed: vm.busy || _choosingSource
                          ? null
                          : () => _chooseSource(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 72),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        textStyle: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add, size: 22),
                          const SizedBox(height: 3),
                          Text(
                            s.t(
                              vm.pickingPhotos ? 'photoPicking' : 'addPhotos',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (vm.locationSource != null) ...[
          if (vm.mediaPicker != null) const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  vm.capturingLocation
                      ? Icons.location_searching
                      : Icons.location_on_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.t(
                      vm.capturingLocation ? 'gpsCapturing' : 'reportGpsOption',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                ),
                Switch(
                  key: ValueKey(
                    attached ? 'remove-report-gps' : 'capture-report-gps',
                  ),
                  value: attached,
                  thumbColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.disabled)) return null;
                    return states.contains(WidgetState.selected)
                        ? theme.colorScheme.onPrimary
                        : Colors.white;
                  }),
                  onChanged: vm.submitting || vm.pickingPhotos
                      ? null
                      : (value) {
                          if (value) {
                            vm.captureLocation();
                          } else {
                            vm.removeLocation();
                          }
                        },
                ),
              ],
            ),
          ),
          if (vm.reporterLocation case final location?)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Tooltip(
                message:
                    '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}',
                child: Text(
                  '${s.t('designGpsAttached')} \u00b7 \u00b1${location.accuracy.round()} m',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
        ],
        if (vm.evidenceError case final error?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                s.t(error),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }
}

class _PhotoTileBorder extends CustomPainter {
  const _PhotoTileBorder(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double offset = 0; offset < metric.length; offset += 7) {
        canvas.drawPath(
          metric.extractPath(offset, (offset + 4).clamp(0, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PhotoTileBorder oldDelegate) =>
      oldDelegate.color != color;
}
