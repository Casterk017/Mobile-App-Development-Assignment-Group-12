import '../../community_chat/models/chat_message_ui_model.dart';
import '../view_models/student_activity_controller.dart';

enum StudentPopupKind { reportUpdate, chatMessage }

/// Live notification popup event emitted by [StudentActivityController]
/// strictly for newly arriving updates after the initial baseline load.
class StudentPopupEvent {
  StudentPopupEvent.reportUpdate(ReportNotice notice)
    : id = 'report:${notice.id}',
      kind = StudentPopupKind.reportUpdate,
      reportNotice = notice,
      roomKey = null,
      chatMessage = null,
      occurredAt = notice.update.at;

  StudentPopupEvent.chatMessage({
    required String roomKey,
    ChatMessageUiModel? message,
    DateTime? occurredAt,
  }) : id = 'chat:$roomKey:${message?.id ?? (occurredAt ?? DateTime.now().toUtc()).microsecondsSinceEpoch}',
       kind = StudentPopupKind.chatMessage,
       reportNotice = null,
       roomKey = roomKey,
       chatMessage = message,
       occurredAt = message?.sentAt ?? occurredAt ?? DateTime.now().toUtc();

  final String id;
  final StudentPopupKind kind;
  final ReportNotice? reportNotice;
  final String? roomKey;
  final ChatMessageUiModel? chatMessage;
  final DateTime occurredAt;
}
