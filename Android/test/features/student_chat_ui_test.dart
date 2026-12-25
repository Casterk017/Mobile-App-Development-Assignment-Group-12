import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_auth.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/views/department_support_page.dart';

import 'support/fake_student_chat.dart';

class ChatTestAuth implements StudentAuthGateway {
  final events = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get signedOut => events.stream;
  @override
  Future<ProfileModel?> restore() async => ProfileModel(
    id: 'account-a',
    email: 'student@example.test',
    displayName: 'Student',
    publicAlias: 'Owl',
    role: UserRole.user,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> selectDepartment(WidgetTester tester, String label) async {
  await tapKey(tester, 'support-department');
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

String draft(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const ValueKey('chat-input')))
    .controller!
    .text;

void main() {
  late FakeStudentChatGateway chat;
  late ChatTestAuth auth;
  setUp(() {
    chat = FakeStudentChatGateway();
    auth = ChatTestAuth();
  });
  tearDown(() async {
    await auth.events.close();
  });

  testWidgets(
    'Community sends confirmed messages, keeps failed drafts, refreshes and clears on logout',
    (tester) async {
      chat.community.records.add(
        chatMessage('old', body: 'Stored community message'),
      );
      await tester.pumpWidget(MyApp(auth: auth, chatGateway: chat));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-chat');
      expect(find.text('Stored community message'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('chat-input')),
        'A constructive safety tip',
      );
      chat.community.failSend = true;
      await tapKey(tester, 'send-message');
      expect(draft(tester), 'A constructive safety tip');
      expect(chat.community.sent, isEmpty);
      chat.community.failSend = false;
      await tester.tap(find.widgetWithText(SnackBarAction, 'Retry'));
      await tester.pumpAndSettle();
      expect(draft(tester), isEmpty);
      expect(chat.community.sent, ['A constructive safety tip']);
      expect(find.text('A constructive safety tip'), findsOneWidget);
      final before = chat.community.loads;
      await tapKey(tester, 'refresh-chat');
      expect(chat.community.loads, before + 1);
      auth.events.add(null);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(find.text('A constructive safety tip'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Admin support creates threads on selection and preserves each department draft',
    (tester) async {
      await tester.pumpWidget(MyApp(auth: auth, chatGateway: chat));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-chat');
      await tester.enterText(
        find.byKey(const ValueKey('chat-input')),
        'Community draft',
      );
      await tapKey(tester, 'admin-group-tab');
      expect(find.byType(DepartmentSupportPage), findsOneWidget);
      expect(chat.opened, isEmpty);
      await selectDepartment(tester, 'Facilities');
      await tester.enterText(
        find.byKey(const ValueKey('chat-input')),
        'Facilities draft',
      );
      await selectDepartment(tester, 'Security');
      expect(draft(tester), isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('chat-input')),
        'Security draft',
      );
      await selectDepartment(tester, 'Facilities');
      expect(draft(tester), 'Facilities draft');
      await tapKey(tester, 'send-message');
      expect(chat.departments[SupportDepartment.facilities]!.sent, [
        'Facilities draft',
      ]);
      expect(chat.departments[SupportDepartment.security]!.sent, isEmpty);
      await tapKey(tester, 'student-group-tab');
      expect(draft(tester), 'Community draft');
      expect(chat.opened, [
        SupportDepartment.facilities,
        SupportDepartment.security,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'older-message control loads earlier history without duplicating records',
    (tester) async {
      chat.community.pageSize = 2;
      chat.community.records.addAll(
        List.generate(5, (i) => chatMessage('message-$i', minute: i)),
      );
      await tester.pumpWidget(MyApp(auth: auth, chatGateway: chat));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-chat');
      final list = find.byKey(const ValueKey('chat-message-list'));
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('load-older-messages')),
        -120,
        scrollable: find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first,
      );
      await tapKey(tester, 'load-older-messages');
      expect(chat.community.loads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'message actions submit reports and block only after confirmation',
    (tester) async {
      chat.community.records.add(
        chatMessage('moderation', sender: 'bad', body: 'Message to moderate'),
      );
      await tester.pumpWidget(MyApp(auth: auth, chatGateway: chat));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-chat');
      await tester.longPress(find.text('Message to moderate'));
      await tester.pumpAndSettle();
      expect(find.text('Report message'), findsOneWidget);
      await tester.tap(find.text('Report message'));
      await tester.pumpAndSettle();
      expect(chat.community.reports, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Report message'));
      await tester.pumpAndSettle();
      expect(chat.community.reports, ['moderation']);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('Message to moderate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block sender'));
      await tester.pumpAndSettle();
      expect(chat.community.blocked, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Block sender'));
      await tester.pumpAndSettle();
      expect(chat.community.blocked, ['bad']);
      expect(find.text('Message to moderate'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'connected department UI supports small screens and large text in $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.8;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MyApp(
            auth: auth,
            chatGateway: chat,
            initialPreferences: StudentPreferenceSnapshot(
              locale: Locale(language),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tapKey(tester, 'nav-chat');
        await tapKey(tester, 'admin-group-tab');
        final index = language == 'ms'
            ? 1
            : language == 'zh'
            ? 2
            : 0;
        await selectDepartment(
          tester,
          CampusStrings.translations['securitySupport']![index],
        );
        expect(find.byKey(const ValueKey('chat-input')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
