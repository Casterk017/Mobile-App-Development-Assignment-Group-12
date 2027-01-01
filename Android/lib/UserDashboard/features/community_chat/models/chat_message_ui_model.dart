enum MessageDelivery {
  demoLocal,
  delivered,
  queued,
  sending,
  needsCheck,
  failed,
}

enum ChatSenderRole { student, departmentAdmin }

class ChatMessageUiModel {
  const ChatMessageUiModel({
    required this.id,
    required this.senderId,
    required this.senderAlias,
    required this.text,
    required this.sentAt,
    this.delivery = MessageDelivery.demoLocal,
    this.role = ChatSenderRole.student,
  });
  final String id;
  final String senderId;
  final String senderAlias;
  final String text;
  final DateTime sentAt;
  final MessageDelivery delivery;

  /// Display metadata supplied by the host; this does not grant privileges.
  final ChatSenderRole role;
}

class ChatMessagePage {
  const ChatMessagePage({
    required this.messages,
    required this.hasOlder,
    this.offline = false,
    this.syncedAt,
  });
  final bool offline;
  final DateTime? syncedAt;
  final List<ChatMessageUiModel> messages;
  final bool hasOlder;
}

enum SupportDepartment {
  facilities('facilitiesSupport'),
  cleaner('cleanerSupport'),
  parking('parkingSupport'),
  security('securitySupport');

  const SupportDepartment(this.labelKey);
  final String labelKey;
}

enum ChatLiveStatus {
  off(''),
  connecting('chatConnecting'),
  live('chatLive'),
  interrupted('chatLiveInterrupted'),
  paused('chatLivePaused');

  const ChatLiveStatus(this.labelKey);
  final String labelKey;
}
