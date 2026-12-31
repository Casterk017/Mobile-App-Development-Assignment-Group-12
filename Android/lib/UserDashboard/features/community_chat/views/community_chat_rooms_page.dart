import 'package:flutter/material.dart';

import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../view_models/community_chat_view_model.dart';
import '../view_models/student_chat_session.dart';
import '../widgets/chat_destination_tile.dart';
import '../widgets/chat_department_icon.dart';
import 'community_chat_page.dart';
import 'department_support_page.dart';

/// Chat home owns drafts; account-owned ViewModels retain confirmed histories.
class CommunityChatRoomsPage extends StatefulWidget {
  const CommunityChatRoomsPage({
    super.key,
    required this.studentGroup,
    required this.adminGroup,
    this.session,
    this.active = true,
  }) : assert(!identical(studentGroup, adminGroup));
  final bool active;
  final StudentChatSession? session;
  final CommunityChatViewModel studentGroup, adminGroup;
  @override
  State<CommunityChatRoomsPage> createState() => _CommunityChatRoomsPageState();
}

class _CommunityChatRoomsPageState extends State<CommunityChatRoomsPage> {
  final _drafts = <String, TextEditingValue>{};
  bool _opening = false;

  Future<void> _open({
    SupportDepartment? department,
    bool previewSupport = false,
  }) async {
    if (_opening || !widget.active) return;
    _opening = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final session = widget.session;
    if (department != null && session != null)
      session.selectDepartment(department);
    final support = department != null || previewSupport;
    final vm = department != null && session != null
        ? session.departments[department]!
        : previewSupport
        ? widget.adminGroup
        : session?.community ?? widget.studentGroup;
    final id =
        department?.name ?? (previewSupport ? 'preview-support' : 'community');
    final draft = _drafts[id] ?? TextEditingValue.empty;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (routeContext) => Scaffold(
            body: SafeArea(
              child: CommunityChatPage(
                viewModel: vm,
                roomIcon: department?.chatIcon,
                initialDraft: draft,
                onDraftChanged: (value) {
                  if (mounted) _drafts[id] = value;
                },
                roomTitleKey:
                    department?.labelKey ??
                    (support ? 'adminGroup' : 'designCampusCommunity'),
                roomAudienceKey: support
                    ? 'privateSupportAudience'
                    : 'communityAudience',
                onBack: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.of(routeContext).pop();
                },
              ),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          key: const ValueKey('chat-home-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
          children: [
            Text(s.t('chat'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 18),
            ChatDestinationTile(
              key: const ValueKey('student-group-tab'),
              title: s.t('designCampusCommunity'),
              icon: Icons.groups_outlined,
              onTap: () => _open(),
            ),
            const SizedBox(height: 16),
            Text(
              s.t('chatDepartmentSupport'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (widget.session != null)
              DepartmentSupportPage(
                onOpenDepartment: (department) => _open(department: department),
              )
            else
              ChatDestinationTile(
                key: const ValueKey('admin-group-tab'),
                title: s.t('adminGroup'),
                icon: Icons.support_agent_outlined,
                onTap: () => _open(previewSupport: true),
              ),
          ],
        ),
      ),
    );
  }
}
