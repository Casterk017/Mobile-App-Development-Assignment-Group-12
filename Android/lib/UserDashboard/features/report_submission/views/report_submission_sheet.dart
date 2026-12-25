import 'package:flutter/material.dart';

import 'report_submission_page.dart';

/// Accidental barrier taps and downward swipes cannot discard an incident draft.
Future<ReportSubmissionResult?> showReportSubmissionSheet({
  required BuildContext context,
  required Widget Function(ScrollController scrollController) builder,
}) => showModalBottomSheet<ReportSubmissionResult>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  constraints: const BoxConstraints(maxWidth: 760),
  builder: (context) => AnimatedPadding(
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOut,
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .88,
        minChildSize: .60,
        maxChildSize: 1,
        shouldCloseOnMinExtent: false,
        builder: (context, scrollController) => ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Column(
              children: [
                SizedBox(
                  height: 18,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
                Expanded(child: builder(scrollController)),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
