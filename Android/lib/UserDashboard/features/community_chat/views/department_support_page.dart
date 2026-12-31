import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../widgets/chat_destination_tile.dart';
import '../widgets/chat_department_icon.dart';

/// Choosing a destination does not open a thread until its row is tapped.
class DepartmentSupportPage extends StatelessWidget {
  const DepartmentSupportPage({
    super.key,
    required this.onOpenDepartment,
    this.unreadCounts = const {},
  });
  final Map<String, int> unreadCounts;
  final ValueChanged<SupportDepartment> onOpenDepartment;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Column(
      children: [
        for (final department in SupportDepartment.values)
          ChatDestinationTile(
            key: ValueKey('support-department-${department.name}'),
            title: s.t(department.labelKey),
            unreadCount: unreadCounts[department.name] ?? 0,
            subtitle: s.t('chatDepartment${department.name}'),
            icon: department.chatIcon,
            onTap: () => onOpenDepartment(department),
          ),
      ],
    );
  }
}
