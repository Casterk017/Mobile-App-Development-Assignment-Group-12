import 'dart:convert';

// HTTP is already used by Supabase; this test replaces its transport locally.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/data/student_activity_gateway.dart';

void main() {
  const student = '00000000-0000-0000-0000-000000000007';
  const room = ActivityRoom(
    '00000000-0000-0000-0000-000000000003',
    'community',
  );
  late SupabaseClient client;
  late SupabaseStudentActivityGateway gateway;
  late List<http.Request> requests;
  late String response;
  setUp(() async {
    requests = [];
    response = '[]';
    client = SupabaseClient(
      'https://example.test',
      'test-public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response(
          response,
          200,
          request: request,
          headers: {
            'content-type': 'application/json',
            'content-range': '*/135',
          },
        );
      }),
    );
    final payload = base64Url
        .encode(utf8.encode(jsonEncode({'sub': student, 'exp': 4102444800})))
        .replaceAll('=', '');
    await client.auth.recoverSession(
      jsonEncode({
        'access_token': 'eyJhbGciOiJIUzI1NiJ9.$payload.test',
        'token_type': 'bearer',
        'refresh_token': 'test-refresh',
        'user': {
          'id': student,
          'app_metadata': {},
          'user_metadata': {},
          'aud': 'authenticated',
          'created_at': '2026-01-01T00:00:00Z',
        },
      }),
    );
    gateway = SupabaseStudentActivityGateway(client: client);
  });
  tearDown(() async => client.dispose());
  test('exact counts exclude own messages and AND the timestamp/ID cursor, without downloading message bodies', () async {
    final at = DateTime.utc(2026, 12, 31, 10, 17, 42, 123, 456);
    final cursor = MessagePosition(at, '00000000-0000-0000-0000-000000000005');
    expect(await gateway.unread(student, room, cursor), 135);
    final request = requests.single;
    expect(request.url.path, '/rest/v1/chat_messages');
    expect(request.url.queryParameters['channel_id'], 'eq.${room.id}');
    expect(request.url.queryParameters['limit'], '0');
    expect(request.url.queryParameters['select'], 'id,sent_at');
    expect(
      request.headers['Prefer'] ?? request.headers['prefer'],
      contains('count=exact'),
    );
    final filters = request.url.queryParametersAll['or']!;
    expect(filters.length, 2);
    expect(filters[0], contains('sender_id.neq.$student'));
    expect(filters[1], contains(at.toIso8601String()));
    expect(filters[1], contains('id.gt.${cursor.id}'));
  });
  test('latest incoming position preserves the server timestamp and stable tie ordering', () async {
    response = jsonEncode([
      {
        'id': '00000000-0000-0000-0000-000000000009',
        'sent_at': '2026-12-31T03:17:42.123456Z',
      },
    ]);
    final latest = await gateway.latestIncoming(student, room);
    expect(latest!.at, DateTime.utc(2026, 12, 31, 3, 17, 42, 123, 456));
    expect(
      requests.single.url.queryParameters['order'],
      'sent_at.desc.nullslast,id.desc.nullslast',
    );
    expect(requests.single.url.queryParameters['limit'], '1');
    await expectLater(
      gateway.unread('another-account', room, null),
      throwsA(isA<StateError>()),
    );
  });
  test('inbox preview reads only the newest authorized message without creating a room', () async {
    response = jsonEncode([
      {
        'id': '00000000-0000-0000-0000-000000000009',
        'channel_id': room.id,
        'sender_id': student,
        'sender_alias_snapshot': 'Student alias',
        'sender_role_snapshot': 'user',
        'body': 'My latest message',
        'sent_at': '2026-12-31T03:17:42.123456Z',
      },
    ]);
    final preview = await gateway.latestMessage(student, room);
    expect(preview!.text, 'My latest message');
    expect(preview.senderId, student);
    expect(preview.sentAt, DateTime.utc(2026, 12, 31, 3, 17, 42, 123, 456));
    final request = requests.single;
    expect(request.method, 'GET');
    expect(request.url.path, endsWith('/chat_messages'));
    expect(request.url.queryParameters['channel_id'], 'eq.${room.id}');
    expect(request.url.queryParameters['limit'], '1');
    expect(
      request.url.queryParameters['order'],
      'sent_at.desc.nullslast,id.desc.nullslast',
    );
    expect(request.url.queryParameters.containsKey('or'), isFalse);
  });

  test(
    'empty preview and account isolation do not issue writes or leak messages',
    () async {
      expect(await gateway.latestMessage(student, room), isNull);
      await expectLater(
        gateway.latestMessage('another-account', room),
        throwsStateError,
      );
      expect(requests.length, 1);
      expect(requests.single.method, 'GET');
      response = jsonEncode([
        {
          'id': 'message',
          'channel_id': 'another-room',
          'body': 'Private',
          'sent_at': '2026-12-31T03:17:42Z',
        },
      ]);
      await expectLater(gateway.latestMessage(student, room), throwsStateError);
    },
  );
}
