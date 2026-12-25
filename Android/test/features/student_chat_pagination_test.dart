import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';

// In-memory HTTP transport: verifies the shared service query without a server,
// a network port, real Supabase credentials, or any additional dependencies.
class MemoryHttpClient implements HttpClient {
  MemoryHttpClient(this.respond);
  final List<Map<String, dynamic>> Function(Uri uri) respond;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      MemoryRequest(respond(url));
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class MemoryHeaders implements HttpHeaders {
  @override
  void forEach(void Function(String, List<String>) action) =>
      action('content-type', ['application/json']);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class MemoryRequest implements HttpClientRequest {
  MemoryRequest(this.rows);
  final List<Map<String, dynamic>> rows;
  @override
  final headers = MemoryHeaders();
  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<HttpClientResponse> close() async =>
      MemoryResponse(utf8.encode(jsonEncode(rows)));
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class MemoryResponse extends Stream<List<int>> implements HttpClientResponse {
  MemoryResponse(this.bytes);
  final List<int> bytes;
  @override
  final headers = MemoryHeaders();
  @override
  int get statusCode => 200;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  int get contentLength => bytes.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => true;
  @override
  String get reasonPhrase => 'OK';
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Map<String, dynamic> message(String id) => {
  'id': id,
  'channel_id': 'community',
  'sender_id': 'me',
  'sender_alias_snapshot': 'Public alias',
  'sender_role_snapshot': 'user',
  'body': 'Example',
  'sent_at': '2026-12-23T00:00:00Z',
};

void main() {
  test('requests newest messages with deterministic ties, returns chronological display order', () async {
    Uri? request;
    await HttpOverrides.runZoned(
      () async {
        final client = SupabaseClient(
          'https://example.test',
          'public-client-key',
        );
        try {
          final result = await ChatService(client: client)
              .getMessages('community', limit: 2);
          expect(result.map((row) => row.id), [
            '00000000-0000-0000-0000-000000000001',
            '00000000-0000-0000-0000-000000000002',
          ]);
          expect(
            request!.queryParameters['order'],
            matches(
              r'^sent_at\.desc(?:\.nullslast)?,id\.desc(?:\.nullslast)?$',
            ),
          );
          expect(request!.queryParameters['limit'], '2');
          expect(request!.queryParameters['channel_id'], 'eq.community');
        } finally {
          await client.dispose();
        }
      },
      createHttpClient: (_) => MemoryHttpClient((uri) {
        request = uri;
        return [
          message('00000000-0000-0000-0000-000000000002'),
          message('00000000-0000-0000-0000-000000000001'),
        ];
      }),
    );
  });
  test('older cursor compares both timestamp and id so equal timestamps are retained', () async {
    Uri? request;
    await HttpOverrides.runZoned(
      () async {
        final client = SupabaseClient(
          'https://example.test',
          'public-client-key',
        );
        try {
          await ChatService(client: client).getMessages(
            'community',
            beforeSentAt: DateTime.utc(2026, 12, 23),
            beforeId: '00000000-0000-0000-0000-000000000003',
          );
          final filter = request!.queryParameters['or']!;
          expect(filter, contains('sent_at.lt.2026-12-23T00:00:00.000Z'));
          expect(
            filter,
            contains(
              'sent_at.eq.2026-12-23T00:00:00.000Z,id.lt.00000000-0000-0000-0000-000000000003',
            ),
          );
        } finally {
          await client.dispose();
        }
      },
      createHttpClient: (_) => MemoryHttpClient((uri) {
        request = uri;
        return [];
      }),
    );
  });
  test('invalid cursor is rejected before any HTTP request', () async {
    var calls = 0;
    await HttpOverrides.runZoned(
      () async {
        final client = SupabaseClient(
          'https://example.test',
          'public-client-key',
        );
        try {
          await expectLater(
            ChatService(client: client).getMessages(
              'community',
              beforeSentAt: DateTime.utc(2026),
              beforeId: 'invalid,filter',
            ),
            throwsA(
              isA<DatabaseException>().having(
                (error) => error.code,
                'code',
                'invalid_message_cursor',
              ),
            ),
          );
          expect(calls, 0);
        } finally {
          await client.dispose();
        }
      },
      createHttpClient: (_) => MemoryHttpClient((uri) {
        calls++;
        return [];
      }),
    );
  });
}
