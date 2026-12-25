import 'package:flutter/material.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../view_models/student_chat_session.dart';
import 'community_chat_page.dart';

class DepartmentSupportPage extends StatelessWidget {
  const DepartmentSupportPage({
    super.key,
    required this.session,
    this.active = true,
  });
  final StudentChatSession session;
  final bool active;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final s = CampusStrings.of(context);
      final opened = session.departments.entries.toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: DropdownButtonFormField<SupportDepartment>(
              key: const ValueKey('support-department'),
              initialValue: session.selectedDepartment,
              isExpanded: true,
              decoration: InputDecoration(labelText: s.t('chooseDepartment')),
              items: [
                for (final department in SupportDepartment.values)
                  DropdownMenuItem(
                    value: department,
                    child: Text(
                      s.t(department.labelKey),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (department) {
                if (department != null) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  session.selectDepartment(department);
                }
              },
            ),
          ),
          Expanded(
            child: session.selectedDepartment == null
                ? SingleChildScrollView(
                    child: StudentStatePanel(
                      icon: Icons.support_agent_outlined,
                      title: s.t('chooseDepartment'),
                      message: s.t('chooseDepartmentBody'),
                    ),
                  )
                : IndexedStack(
                    index: opened.indexWhere(
                      (entry) => entry.key == session.selectedDepartment,
                    ),
                    children: [
                      for (final entry in opened)
                        CommunityChatPage(
                          key: ValueKey('department-${entry.key.name}'),
                          viewModel: entry.value,
                          active:
                              active && session.selectedDepartment == entry.key,
                          roomTitleKey: entry.key.labelKey,
                          roomAudienceKey: 'privateSupportAudience',
                        ),
                    ],
                  ),
          ),
        ],
      );
    },
  );
}
