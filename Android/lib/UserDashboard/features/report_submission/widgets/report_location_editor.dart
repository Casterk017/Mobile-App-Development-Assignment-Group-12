import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../view_models/report_submission_view_model.dart';

/// Optional phone GPS, independent of the incident's selected campus pin.
class ReportLocationEditor extends StatelessWidget {
  const ReportLocationEditor({super.key, required this.vm});

  final ReportSubmissionViewModel vm;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final capturing = vm.capturingLocation;
    final attached = vm.reporterLocation != null;
    final error = vm.locationError;
    final locked = !vm.active || vm.submitting || vm.confirmed != null;
    final title = s.t(
      capturing
          ? 'reportGpsLoading'
          : attached
          ? 'reportGpsAttached'
          : 'reportGpsCurrent',
    );

    final identity = Row(
      children: [
        SizedBox(
          width: 30,
          height: 30,
          child: capturing
              ? Padding(
                  padding: const EdgeInsets.all(5),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.primary,
                  ),
                )
              : Icon(
                  attached ? Icons.check_circle : Icons.my_location,
                  color: colors.primary,
                  size: 26,
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.t('reportGpsOptional'),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!capturing && (!attached || error != null))
          OutlinedButton.icon(
            key: const ValueKey('capture-report-gps'),
            onPressed: locked || vm.busy ? null : vm.captureLocation,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: theme.textTheme.labelSmall?.copyWith(fontSize: 11),
            ),
            icon: Icon(
              error == null ? Icons.my_location : Icons.refresh,
              size: 16,
            ),
            label: Text(s.t(error == null ? 'reportGpsGet' : 'reportGpsRetry')),
          ),
        if (attached || capturing)
          TextButton(
            key: const ValueKey('remove-report-gps'),
            onPressed: locked ? null : vm.removeLocation,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: theme.textTheme.labelSmall?.copyWith(fontSize: 12),
            ),
            child: Text(s.t(capturing ? 'cancel' : 'reportGpsRemove')),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 315 ||
                MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
                (attached && error != null);
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: actions,
                  ),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: identity),
                const SizedBox(width: 8),
                actions,
              ],
            );
          },
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(
                s.t(error),
                key: const ValueKey('report-gps-error'),
                style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ),
      ],
    );
  }
}
