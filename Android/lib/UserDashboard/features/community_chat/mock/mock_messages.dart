import '../models/chat_message_ui_model.dart';

List<ChatMessageUiModel> mockMessages() => [
  ChatMessageUiModel(
    id: 'demo-m1',
    senderId: 'demo-fern',
    senderAlias: 'Student 1',
    text: 'A small reminder to keep accessible entrances clear. It makes a difference for everyone.',
    sentAt: DateTime(2026, 11, 22, 9, 10),
  ),
  ChatMessageUiModel(
    id: 'demo-m2',
    senderId: 'demo-admin',
    senderAlias: 'Department Admin',
    role: ChatSenderRole.departmentAdmin,
    text: 'Good reminder! Please use the official report form for maintenance issues rather than sharing personal details here.',
    sentAt: DateTime(2026, 11, 22, 9, 14),
  ),
  ChatMessageUiModel(
    id: 'demo-m3',
    senderId: 'demo-student',
    senderAlias: 'You',
    text: 'Thanks for keeping this space helpful and respectful.',
    sentAt: DateTime(2026, 11, 22, 9, 16),
  ),
];

/// Independent sample histories for the two student-facing rooms.
List<ChatMessageUiModel> mockStudentGroupMessages() => mockMessages()
    .where((message) => message.role == ChatSenderRole.student)
    .toList();
List<ChatMessageUiModel> mockAdminGroupMessages() => [
  ChatMessageUiModel(
    id: 'admin-demo-1',
    senderId: 'demo-student',
    senderAlias: 'You',
    text: 'Where should we report a broken light near a campus walkway?',
    sentAt: DateTime(2026, 11, 22, 10, 0),
  ),
  ChatMessageUiModel(
    id: 'admin-demo-2',
    senderId: 'demo-admin',
    senderAlias: 'Department Admin',
    role: ChatSenderRole.departmentAdmin,
    text: 'Please use the incident report form with the location. Keep personal incident details out of this group.',
    sentAt: DateTime(2026, 11, 22, 10, 2),
  ),
];
