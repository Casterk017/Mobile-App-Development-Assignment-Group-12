import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../notifications/view_models/student_activity_controller.dart';
import '../../notifications/data/student_activity_gateway.dart';

import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../view_models/community_chat_view_model.dart';
import '../view_models/student_chat_session.dart';
import '../widgets/chat_destination_tile.dart';
import '../widgets/chat_department_icon.dart';
import '../widgets/chat_style.dart';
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
          builder: (routeContext) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              body: ColoredBox(
                color: ChatStyle.headerStart,
                child: SafeArea(
                  bottom: false,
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
          ),
        ),
      );
    } finally {
      vm.removeListener(trackRead);
      widget.activity?.closeRoom();
      if (mounted) {
        _opening = false;
        // Refresh directory metadata after returning; this never marks a room read.
        final activity = widget.activity;
        if (activity != null) unawaited(activity.refresh());
      }
    }
  }

  ChatMessageUiModel? _preview(String key, CommunityChatViewModel? vm) {
    final activity = widget.activity;
    if (activity?.hasPreviewFor(key) ?? false) return activity!.previewFor(key);
    final messages = vm?.messages;
    return messages == null || messages.isEmpty ? null : messages.last;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.studentGroup,
      widget.adminGroup,
      if (widget.session != null) ...[
        widget.session!,
        widget.session!.community,
        ...widget.session!.departments.values,
      ],
      if (widget.activity != null) widget.activity!,
    ]),
    builder: (context, _) {
      final s = CampusStrings.of(context);
      final theme = Theme.of(context);
      final session = widget.session;
      final activity = widget.activity;
      final studentId =
          session?.studentId ?? widget.studentGroup.currentStudentId;
      final community = _preview(
        'community',
        session?.community ?? widget.studentGroup,
      );
      final previews = <String, ChatMessageUiModel?>{};
      for (final department in SupportDepartment.values) {
        final vm = session?.departments[department];
        final message = _preview(department.name, vm);
        if (message != null ||
            vm != null ||
            (activity?.hasInboxPreviews == true && !activity!.previewError)) {
          previews[department.name] = message;
        }
      }
      final generic = _preview('preview-support', widget.adminGroup);
      return ColoredBox(
        color: theme.scaffoldBackgroundColor,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              key: const ValueKey('chat-home-list'),
              padding: const EdgeInsets.only(bottom: 20),
              children: [
                Container(
                  key: const ValueKey('chat-inbox-header'),
                  constraints: const BoxConstraints(minHeight: 84),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    gradient: ChatStyle.headerGradient(context),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 29,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.t('chat'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (activity?.hasError ?? false)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.cloud_off_outlined),
                          title: Text(s.t('unreadSyncError')),
                          trailing: TextButton(
                            onPressed: activity!.reload,
                            child: Text(s.t('retry')),
                          ),
                        ),
                      if (activity?.previewError ?? false)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.cloud_off_outlined),
                          title: Text(s.t('chatPreviewUnavailable')),
                          trailing: TextButton(
                            onPressed: activity!.refresh,
                            child: Text(s.t('retry')),
                          ),
                        ),
                      if (activity?.storageError ?? false)
                        Text(s.t('activityStorageError')),
                      Text(
                        s.t('chatCommunitySection'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ChatDestinationTile(
                        key: const ValueKey('student-group-tab'),
                        title: s.t('designCampusCommunity'),
                        subtitle: community == null
                            ? s.t('chatOpenConversation')
                            : chatPreviewText(context, community, studentId),
                        messageAt: community?.sentAt,
                        unreadCount: activity?.unreadFor('community') ?? 0,
                        icon: Icons.groups_outlined,
                        onTap: () => _open(),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        s.t('chatDepartmentSupport'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (session != null)
                        DepartmentSupportPage(
                          previews: previews,
                          currentStudentId: studentId,
                          unreadCounts: {
                            for (final d in SupportDepartment.values)
                              d.name: activity?.unreadFor(d.name) ?? 0,
                          },
                          onOpenDepartment: (department) =>
                              _open(department: department),
                        )
                      else
                        ChatDestinationTile(
                          key: const ValueKey('admin-group-tab'),
                          title: s.t('adminGroup'),
                          subtitle: generic == null
                              ? s.t('chatStartConversation')
                              : chatPreviewText(context, generic, studentId),
                          messageAt: generic?.sentAt,
                          icon: Icons.support_agent_outlined,
                          onTap: () => _open(previewSupport: true),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
