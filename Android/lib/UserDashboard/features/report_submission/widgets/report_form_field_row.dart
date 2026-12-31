import 'package:flutter/material.dart';

/// Side labels match the compact mockup, stacking for enlarged text.
class ReportFormFieldRow extends StatelessWidget {
  const ReportFormFieldRow({
    super.key,
    required this.label,
    required this.child,
    this.multiline = false,
  });
  final String label;
  final Widget child;
  final bool multiline;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final title = Text(
        '$label *',
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(fontSize: 12, height: 1.3),
      );
      final field = Semantics(label: label, child: child);
      if (largeText || constraints.maxWidth < 245) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [title, const SizedBox(height: 5), field],
        );
      }
      return Row(
        crossAxisAlignment: multiline
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: (constraints.maxWidth * .25).clamp(70, 94).toDouble(),
            child: Padding(
              padding: EdgeInsets.only(top: multiline ? 10 : 0),
              child: title,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: field),
        ],
      );
    },
  );
}
