import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../../../app/app_theme.dart';
import '../view_models/community_chat_view_model.dart';
import 'community_chat_page.dart';

/// Each room has a separate host-owned ViewModel, composer, history and scroll.
/// Room membership and moderation must be enforced by the backend.
class CommunityChatRoomsPage extends StatefulWidget {
  const CommunityChatRoomsPage({
    super.key,
    required this.studentGroup,
    required this.adminGroup,
  }) : assert(!identical(studentGroup, adminGroup));
  final CommunityChatViewModel studentGroup;
  final CommunityChatViewModel adminGroup;
  @override
  State<CommunityChatRoomsPage> createState() => _CommunityChatRoomsPageState();
}

class _CommunityChatRoomsPageState extends State<CommunityChatRoomsPage> {
  int _room = 0;
  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                s.t('compactCommunity'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (MediaQuery.textScalerOf(context).scale(1) <= 1.3) ...[
                const SizedBox(height: 6),
                Text(
                  s.t('communitySubtitle'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              CampusTabs<int>(
                values: const [0, 1],
                labels: [s.t('studentsTab'), s.t('adminsTab')],
                keys: const [
                  ValueKey('student-group-tab'),
                  ValueKey('admin-group-tab'),
                ],
                selected: _room,
                onSelected: (value) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() => _room = value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _room,
            children: [
              CommunityChatPage(
                key: const ValueKey('student-group-page'),
                viewModel: widget.studentGroup,
                roomTitleKey: 'studentGroup',
                roomAudienceKey: 'studentsAudience',
              ),
              CommunityChatPage(
                key: const ValueKey('admin-group-page'),
                viewModel: widget.adminGroup,
                roomTitleKey: 'adminGroup',
                roomAudienceKey: 'studentsAdminsAudience',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
