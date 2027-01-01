import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../Database/database.dart';
import '../../community_chat/models/chat_message_ui_model.dart';

/// A server message position; never a phone-clock timestamp.
class MessagePosition implements Comparable<MessagePosition> {
  const MessagePosition(this.at, this.id);
  final DateTime at;
  final String id;
  @override
  int compareTo(MessagePosition other) {
    final time = at.compareTo(other.at);
    return time == 0 ? id.compareTo(other.id) : time;
  }

  Map<String, String> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'id': id,
  };
  static MessagePosition fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id)) {
      throw const FormatException('Invalid message position');
    }
    return MessagePosition(DateTime.parse(json['at'] as String), id);
  }
}

class ActivityRoom {
  const ActivityRoom(this.id, this.key);
  final String id;

  /// community, facilities, cleaner, parking or security.
  final String key;
}

abstract class StudentActivityGateway {
  Future<List<ActivityRoom>> rooms(String studentId);
  Future<int> unread(
    String studentId,
    ActivityRoom room,
    MessagePosition? after,
  );
  Future<MessagePosition?> latestIncoming(String studentId, ActivityRoom room);

  /// The callback is also invoked after connecting/reconnecting.
  Future<void> Function() watch(String studentId, void Function() onChanged);
}

/// Optional inbox capability. Reading a preview never opens/creates a channel
/// and never advances the student's read position.
abstract interface class StudentRoomPreviewGateway {
  Future<ChatMessageUiModel?> latestMessage(
    String studentId,
    ActivityRoom room,
  );
}

/// Student-owned read adapter. RLS remains authoritative; no schema/service edits.
class SupabaseStudentActivityGateway
    implements StudentActivityGateway, StudentRoomPreviewGateway {
  SupabaseStudentActivityGateway({SupabaseClient? client, ChatService? chats})
    : _client = client,
      _chats = chats ?? ChatService(client: client);
  final SupabaseClient? _client;
  final ChatService _chats;
  SupabaseClient get _db => _client ?? DatabaseConfig.client;
  void _check(String id) {
    if (_db.auth.currentUser?.id != id) throw StateError('Account changed.');
  }

  @override
  Future<List<ActivityRoom>> rooms(String studentId) async {
    _check(studentId);
    final community = await _chats.getCommunityChannel();
    final support = await _chats.getMyDepartmentChats();
    _check(studentId);
    return [
      ActivityRoom(community.id, 'community'),
      for (final room in support)
        if (room.studentId == studentId &&
            [
              'facilities',
              'cleaner',
              'parking',
              'security',
            ].contains(room.department?.value))
          ActivityRoom(room.id, room.department!.value),
    ];
  }

  PostgrestFilterBuilder<List<Map<String, dynamic>>> _incoming(
    String studentId,
    ActivityRoom room,
  ) => _db
      .from('chat_messages')
      .select('id,sent_at')
      .eq('channel_id', room.id)
      .or('sender_id.is.null,sender_id.neq.$studentId');
  @override
  Future<int> unread(
    String studentId,
    ActivityRoom room,
    MessagePosition? after,
  ) async {
    _check(studentId);
    var query = _incoming(studentId, room);
    if (after != null) {
      final time = after.at.toUtc().toIso8601String();
      query = query.or(
        'sent_at.gt.$time,and(sent_at.eq.$time,id.gt.${after.id})',
      );
    }
    final result = await query.limit(0).count(CountOption.exact);
    _check(studentId);
    return result.count;
  }

  @override
  Future<ChatMessageUiModel?> latestMessage(
    String studentId,
    ActivityRoom room,
  ) async {
    _check(studentId);
    final messages = await _chats.getMessages(room.id, limit: 1);
    _check(studentId);
    if (messages.isEmpty) return null;
    final message = messages.last;
    if (message.channelId != room.id)
      throw StateError('Message belongs to another conversation.');
    return ChatMessageUiModel(
      id: message.id,
      senderId: message.senderId ?? '',
      senderAlias: message.senderAlias,
      text: message.body,
      sentAt: message.sentAt,
      delivery: MessageDelivery.delivered,
      role: message.isStaff
          ? ChatSenderRole.departmentAdmin
          : ChatSenderRole.student,
    );
  }

  @override
  Future<MessagePosition?> latestIncoming(
    String studentId,
    ActivityRoom room,
  ) async {
    _check(studentId);
    final rows = await _incoming(
      studentId,
      room,
    ).order('sent_at', ascending: false).order('id', ascending: false).limit(1);
    _check(studentId);
    if (rows.isEmpty) return null;
    return MessagePosition(
      DateTime.parse(rows.first['sent_at'] as String),
      rows.first['id'] as String,
    );
  }

  @override
  Future<void> Function() watch(String studentId, void Function() onChanged) {
    _check(studentId);
    var active = true;
    void changed(PostgresChangePayload _) {
      if (active) onChanged();
    }

    final channel = _db
        .channel(
          'student-activity-$studentId-${DateTime.now().microsecondsSinceEpoch}',
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_messages',
          callback: changed,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_channels',
          callback: changed,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_blocked_users',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'blocker_id',
            value: studentId,
          ),
          callback: changed,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'report_updates',
          callback: changed,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'reporter_id',
            value: studentId,
          ),
          callback: changed,
        )
        .subscribe((status, _) {
          if (active && status == RealtimeSubscribeStatus.subscribed)
            onChanged();
        });
    return () async {
      active = false;
      await _db.removeChannel(channel);
    };
  }
}
