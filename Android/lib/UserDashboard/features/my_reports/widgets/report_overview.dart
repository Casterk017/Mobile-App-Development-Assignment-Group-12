import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/report_ui_model.dart';
import '../view_models/my_reports_view_model.dart';
import 'report_history_card.dart';

/// Analytics use the same authorized, filtered, successfully submitted records
/// as the header. Drafts and technical submission failures never enter charts.
class ReportOverview extends StatelessWidget {
  const ReportOverview({super.key, required this.vm, required this.onHistory});
  final MyReportsViewModel vm;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final total = vm.submittedReports.length;
    final resolved = vm.count(ReportStatus.resolved);
    final rate = vm.resolutionPercentage;
    final categories = <String, int>{};
    for (final report in vm.submittedReports) {
      categories.update(
        report.categoryKey,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final keys = categories.keys.toList()
      ..sort((a, b) {
        final countOrder = categories[b]!.compareTo(categories[a]!);
        return countOrder == 0
            ? s.reportCategory(a).compareTo(s.reportCategory(b))
            : countOrder;
      });
    final label = s
        .t('reportsResolvedCount')
        .replaceAll('{resolved}', '$resolved')
        .replaceAll('{count}', '$total');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CampusPanel(
          key: const ValueKey('report-status-panel'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('reportsStatusHeading'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final text = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rate == null ? '\u2014' : '${rate.toStringAsFixed(0)}%',
                        key: const ValueKey('report-resolution-rate'),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontSize: 40,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s.t('resolved'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(label, style: theme.textTheme.bodySmall),
                    ],
                  );
                  final ring = ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 100,
                      child: CustomPaint(
                        painter: _ResolutionRing(
                          fraction: rate == null ? 0 : rate / 100,
                          color: colors.primary,
                          background: colors.primaryContainer,
                        ),
                      ),
                    ),
                  );
                  if (MediaQuery.textScalerOf(context).scale(1) > 1.3 ||
                      constraints.maxWidth < 300) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text,
                        const SizedBox(height: 16),
                        Center(child: ring),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: text),
                      const SizedBox(width: 16),
                      ring,
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              Semantics(
                label: s.t('statusBreakdown'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 12,
                    child: total == 0
                        ? ColoredBox(color: colors.outlineVariant)
                        : Row(
                            children: [
                              for (final status in ReportStatus.values)
                                if (vm.count(status) > 0)
                                  Expanded(
                                    flex: vm.count(status),
                                    child: ColoredBox(
                                      color: reportStatusAccent(status),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1 : 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      for (final status in ReportStatus.values)
                        SizedBox(
                          width:
                              (constraints.maxWidth - (columns - 1) * 12) /
                              columns,
                          child: Row(
                            children: [
                              Icon(
                                Icons.circle,
                                size: 10,
                                color: reportStatusAccent(status),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${s.t(status.labelKey)}  ${vm.count(status)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        CampusPanel(
          key: const ValueKey('report-category-panel'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.t('reportsByCategory'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              for (final category in keys)
                Padding(
                  key: ValueKey('category-summary-$category'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final name = Text(
                        s.reportCategory(category),
                        style: theme.textTheme.bodySmall,
                      );
                      final count = Text(
                        '${categories[category]}',
                        style: theme.textTheme.labelLarge,
                      );
                      final bar = ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: categories[category]! / total,
                          minHeight: 9,
                          color: colors.primary,
                          backgroundColor: colors.primaryContainer,
                          semanticsLabel: s.reportCategory(category),
                          semanticsValue:
                              '${(categories[category]! / total * 100).round()}%',
                        ),
                      );
                      if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: name),
                                const SizedBox(width: 8),
                                count,
                              ],
                            ),
                            const SizedBox(height: 8),
                            bar,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(flex: 4, child: name),
                          const SizedBox(width: 8),
                          count,
                          const SizedBox(width: 16),
                          Expanded(flex: 5, child: bar),
                        ],
                      );
                    },
                  ),
                ),
              if (keys.isEmpty)
                Text(
                  s.t('reportsNoCategoryData'),
                  style: theme.textTheme.bodySmall,
                ),
              Divider(height: 1, color: colors.outlineVariant),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('overview-view-history'),
                  onPressed: onHistory,
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                  iconAlignment: IconAlignment.end,
                  label: Text(s.t('reportsViewHistory')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResolutionRing extends CustomPainter {
  const _ResolutionRing({
    required this.fraction,
    required this.color,
    required this.background,
  });
  final double fraction;
  final Color color, background;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(8);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..color = background;
    canvas.drawOval(rect, paint);
    if (fraction > 0) {
      paint.color = color;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * fraction.clamp(0, 1),
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ResolutionRing oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.color != color ||
      oldDelegate.background != background;
}
