import 'chat_message_ui_model.dart';

class PendingChatMessage {
  const PendingChatMessage({
    required this.id,
    required this.owner,
    required this.room,
    required this.body,
    required this.alias,
    required this.createdAt,
    this.delivery = MessageDelivery.queued,
    this.channelId,
    this.serverTime,
    this.confirmedAt,
  });
  final String id, owner, room, body, alias;
  final DateTime createdAt;
  final MessageDelivery delivery;
  final String? channelId;
  final DateTime? serverTime, confirmedAt;
  bool get pending => delivery != MessageDelivery.delivered;
  ChatMessageUiModel get message => ChatMessageUiModel(
    id: id,
    senderId: owner,
    senderAlias: alias,
    text: body,
    sentAt: serverTime ?? createdAt,
    delivery: delivery,
  );
  PendingChatMessage copy({
    MessageDelivery? delivery,
    String? channelId,
    String? alias,
    DateTime? serverTime,
    DateTime? confirmedAt,
  }) => PendingChatMessage(
    id: id,
    owner: owner,
    room: room,
    body: body,
    alias: alias ?? this.alias,
    createdAt: createdAt,
    delivery: delivery ?? this.delivery,
    channelId: channelId ?? this.channelId,
    serverTime: serverTime ?? this.serverTime,
    confirmedAt: confirmedAt ?? this.confirmedAt,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'owner': owner,
    'room': room,
    'body': body,
    'alias': alias,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'delivery': delivery.name,
    'channelId': channelId,
    'serverTime': serverTime?.toUtc().toIso8601String(),
    'confirmedAt': confirmedAt?.toUtc().toIso8601String(),
  };
  factory PendingChatMessage.fromJson(Map<String, dynamic> row) {
    final delivery = MessageDelivery.values.byName(row['delivery'] as String);
    final body = row['body'] as String;
    final room = row['room'] as String;
    if (body.trim().isEmpty ||
        body.length > 1000 ||
        (room != 'community' &&
            !SupportDepartment.values.any((d) => d.name == room)) ||
        delivery == MessageDelivery.demoLocal)
      throw const FormatException('Invalid queued message.');
    return PendingChatMessage(
      id: row['id'] as String,
      owner: row['owner'] as String,
      room: room,
      body: body,
      alias: row['alias'] as String,
      createdAt: DateTime.parse(row['createdAt'] as String),
      delivery: delivery,
      channelId: row['channelId'] as String?,
      serverTime: row['serverTime'] == null
          ? null
          : DateTime.parse(row['serverTime'] as String),
      confirmedAt: row['confirmedAt'] == null
          ? null
          : DateTime.parse(row['confirmedAt'] as String),
    );
  }
}
