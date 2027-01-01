import 'package:supabase_flutter/supabase_flutter.dart'
    show SupabaseClient, PostgrestException;

import '../../../../Database/database.dart';
import '../models/chat_message_ui_model.dart';
import '../models/pending_chat_message.dart';
import 'student_chat_outbox.dart';

/// Student-owned adapter uses the existing table/RLS with a stable UUID. No SQL
/// migration or change to the team's shared ChatService is needed.
class SupabaseChatOutboxTransport implements StudentChatQueueTransport {
  SupabaseChatOutboxTransport({
    SupabaseClient? client,
    ChatService? service,
    String? Function()? currentUserId,
  }) : _client = client,
       _service = service ?? ChatService(),
       _currentUserId =
           currentUserId ?? (() => DatabaseConfig.client.auth.currentUser?.id);
  final SupabaseClient? _client;
  final ChatService _service;
  final String? Function() _currentUserId;
  SupabaseClient get _db => _client ?? DatabaseConfig.client;
  void _check(String owner) {
    if (_currentUserId() != owner) throw StateError('Chat account changed.');
  }

  @override
  Future<String> resolve(String owner, String room) async {
    _check(owner);
    final channel = room == 'community'
        ? await _service.getCommunityChannel()
        : await _service.getOrCreateDepartmentChat(switch (SupportDepartment
              .values
              .byName(room)) {
            SupportDepartment.facilities => AdminDepartment.facilities,
            SupportDepartment.cleaner => AdminDepartment.cleaner,
            SupportDepartment.parking => AdminDepartment.parking,
            SupportDepartment.security => AdminDepartment.security,
          });
    _check(owner);
    if ((room == 'community' && channel.type != ChatChannelType.community) ||
        (room != 'community' &&
            (channel.type != ChatChannelType.userAdmin ||
                channel.studentId != owner ||
                channel.department?.value != room))) {
      throw StateError('Wrong queued conversation.');
    }
    return channel.id;
  }

  @override
  Future<ChatMessageRecord?> receipt(PendingChatMessage message) async {
    _check(message.owner);
    final row = await _db
        .from('chat_messages')
        .select()
        .eq('id', message.id)
        .eq('sender_id', message.owner)
        .maybeSingle()
        .timeout(const Duration(seconds: 8));
    _check(message.owner);
    return row == null ? null : ChatMessageRecord.fromJson(row);
  }

  @override
  Future<ChatMessageRecord> send(PendingChatMessage message) async {
    _check(message.owner);
    try {
      final row = await _db
          .from('chat_messages')
          .insert({
            'id': message.id,
            'channel_id': message.channelId!,
            'sender_id': message.owner,
            'body': message.body,
          })
          .select()
          .single();
      _check(message.owner);
      return ChatMessageRecord.fromJson(row);
    } catch (error) {
      // A repeated UUID cannot create a second message. Verify its receipt.
      if (error is PostgrestException && error.code == '23505') {
        final existing = await receipt(message);
        if (existing != null) return existing;
      }
      throwMappedDatabaseError(error, fallbackCode: 'queued_chat_send_failed');
    }
  }
}
