import 'package:flutter/material.dart';

import '../../notifications/view_models/student_activity_controller.dart';
import '../../notifications/data/student_activity_gateway.dart';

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
    this.activity,
    this.active = true,
  }) : assert(!identical(studentGroup, adminGroup));
  final bool active;
  final StudentActivityController? activity;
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
    // Read state belongs to the actual conversation, never the chat directory.
    var trackingRead = false;
    void trackRead() {
      final ready = !vm.loading && !vm.hasError;
      if (ready) {
        trackingRead = true;
        final incoming = vm.messages.where(
          (m) => m.senderId != vm.currentStudentId,
        );
        final latest = incoming.isEmpty ? null : incoming.last;
        // Only advance through messages actually loaded into this conversation.
        widget.activity?.openRoom(
          id,
          readDisplayedOnly: true,
          displayedThrough: latest == null
              ? null
              : MessagePosition(latest.sentAt, latest.id),
        );
      } else if (!ready && trackingRead) {
        trackingRead = false;
        widget.activity?.closeRoom();
      }
    }

    vm.addListener(trackRead);
    trackRead();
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
      vm.removeListener(trackRead);
      widget.activity?.closeRoom();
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
            if (widget.activity?.hasError ?? false)
              ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                title: Text(s.t('unreadSyncError')),
                trailing: TextButton(
                  onPressed: widget.activity!.reload,
                  child: Text(s.t('retry')),
                ),
              ),
            if (widget.activity?.storageError ?? false)
              Text(s.t('activityStorageError')),
            ChatDestinationTile(
              key: const ValueKey('student-group-tab'),
              title: s.t('designCampusCommunity'),
              unreadCount: widget.activity?.unreadFor('community') ?? 0,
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
                unreadCounts: {
                  for (final d in SupportDepartment.values)
                    d.name: widget.activity?.unreadFor(d.name) ?? 0,
                },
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
