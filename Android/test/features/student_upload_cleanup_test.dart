import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';

import 'student_chat_pagination_test.dart' show MemoryHeaders, MemoryResponse;

class UploadTransport implements HttpClient {
  int uploads = 0, inserts = 0, deletes = 0;
  bool failUpload = true, failCleanup = false;
  final removed = <String>[];
  @override
  Future<HttpClientRequest> openUrl(String method, Uri uri) async =>
      UploadRequest(this, method, uri);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class UploadRequest implements HttpClientRequest {
  UploadRequest(this.transport, this.method, this.uri);
  final UploadTransport transport;
  @override
  final String method;
  @override
  final Uri uri;
  final body = <int>[];
  @override
  final headers = MemoryHeaders();
  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final bytes in stream) {
      body.addAll(bytes);
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    Object response;
    var code = 200;
    if (uri.path.contains('/auth/v1/token')) {
      response = {
        'access_token': 'test-session',
        'refresh_token': 'test-refresh',
        'token_type': 'bearer',
        'expires_in': 3600,
        'user': {
          'id': '00000000-0000-0000-0000-000000000001',
          'aud': 'authenticated',
          'role': 'authenticated',
          'email': 'fixture@example.test',
          'created_at': '2026-12-24T00:00:00Z',
          'app_metadata': {},
          'user_metadata': {},
        },
      };
    } else if (method == 'DELETE') {
      transport.deletes++;
      transport.removed.addAll(
        (jsonDecode(utf8.decode(body))['prefixes'] as List).cast<String>(),
      );
      code = transport.failCleanup ? 500 : 200;
      response = transport.failCleanup
          ? {'message': 'cleanup unavailable'}
          : [];
    } else if (uri.path.contains('/storage/v1/object/')) {
      transport.uploads++;
      code = transport.failUpload && transport.uploads == 2 ? 400 : 200;
      response = code == 200
          ? {'Key': uri.path}
          : {'message': 'upload rejected', 'statusCode': '400'};
    } else {
      transport.inserts++;
      code = 500;
      response = {'message': 'unknown insert result', 'code': 'unknown'};
    }
    return UploadResponse(utf8.encode(jsonEncode(response)), code);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class UploadResponse extends MemoryResponse {
  UploadResponse(super.bytes, this.code);
  final int code;
  @override
  int get statusCode => code;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final transport = UploadTransport();
  setUpAll(() async {
    await HttpOverrides.runZoned(() async {
      await DatabaseConfig.initializeWithCredentials(
        url: 'https://example.test',
        anonKey: 'public-test-key',
      );
      await DatabaseConfig.client.auth.signInWithPassword(
        email: 'fixture@example.test',
        password: 'fixture-only',
      );
    }, createHttpClient: (_) => transport);
  });
  tearDownAll(() async {
    await DatabaseConfig.client.dispose();
  });
  Future<void> submit() async {
    await ReportService().submitReport(
      categoryKey: 'lighting',
      title: 'Light',
      location: 'Library',
      description: 'Broken light',
      attachments: [
        for (var i = 0; i < 3; i++)
          ReportAttachmentUpload(
            fileName: '$i.png',
            bytes: Uint8List.fromList([1, 2, 3]),
          ),
      ],
    );
  }

  setUp(() {
    transport.uploads = 0;
    transport.inserts = 0;
    transport.deletes = 0;
    transport.removed.clear();
    transport.failUpload = true;
    transport.failCleanup = false;
  });
  test(
    'failed later upload cleans only confirmed earlier uploads before insert',
    () async {
      await expectLater(submit(), throwsA(isA<DatabaseException>()));
      expect(transport.uploads, 2);
      expect(transport.inserts, 0);
      expect(transport.deletes, 1);
      expect(transport.removed, hasLength(1));
      expect(transport.removed.single, endsWith('/0_0.png'));
    },
  );
  test('cleanup failure preserves upload failure and never inserts', () async {
    transport.failCleanup = true;
    await expectLater(
      submit(),
      throwsA(
        isA<DatabaseException>().having(
          (error) => error.message,
          'original upload error',
          'upload rejected',
        ),
      ),
    );
    expect(transport.deletes, 1);
    expect(transport.inserts, 0);
  });
  test(
    'uncertain insert never deletes photos that may belong to a saved report',
    () async {
      transport.failUpload = false;
      await expectLater(submit(), throwsA(isA<DatabaseException>()));
      expect(transport.uploads, 3);
      expect(transport.inserts, 1);
      expect(transport.deletes, 0);
    },
  );
}
