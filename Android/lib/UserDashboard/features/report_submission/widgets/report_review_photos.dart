import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/report_evidence.dart';

/// Pre-submission previews use the frozen draft's local bytes, without uploading.
class ReportReviewPhotos extends StatelessWidget {
  const ReportReviewPhotos({super.key, required this.photos});
  final List<ReportPhoto> photos;

  Future<void> _preview(BuildContext context, int index) => showDialog<void>(
    context: context,
    builder: (context) {
      final s = CampusStrings.of(context);
      return Dialog(
        key: const ValueKey('report-review-photo-preview'),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.all(16),
        child: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(context).height * .72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${s.t('reportPhotos')} ${index + 1}/${photos.length}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('close-report-review-photo'),
                      tooltip: s.t('close'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 5,
                  child: Center(
                    child: Image.memory(
                      photos[index].bytes,
                      key: const ValueKey('report-review-full-photo'),
                      fit: BoxFit.contain,
                      semanticLabel: '${s.t('reportPhotos')} ${index + 1}',
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined, size: 40),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) return const SizedBox.shrink();
    final s = CampusStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (index, photo) in photos.indexed)
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('report-review-photo-$index'),
                onTap: () => _preview(context, index),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Image.memory(
                    photo.bytes,
                    fit: BoxFit.cover,
                    cacheWidth: 192,
                    semanticLabel: '${s.t('reportPhotos')} ${index + 1}',
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
