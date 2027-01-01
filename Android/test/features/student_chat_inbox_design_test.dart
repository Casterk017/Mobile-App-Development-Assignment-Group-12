import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/widgets/chat_destination_tile.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/data/student_activity_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/view_models/student_activity_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/widgets/unread_badge.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';

import 'student_activity_test.dart' show ActivityFake, ReportsFake;
import 'student_chat_ui_test.dart' show ChatTestAuth;
import 'student_ui_test.dart' show capturePreview;
import 'support/fake_student_chat.dart';

class PreviewActivity extends ActivityFake
    implements StudentRoomPreviewGateway {
  final previews = <String, ChatMessageUiModel?>{};
  bool failPreviews = false;
  Completer<ChatMessageUiModel?>? pendingPreview;
  Completer<void>? previewStarted;
  @override
  Future<ChatMessageUiModel?> latestMessage(
    String studentId,
    ActivityRoom room,
  ) async {
    if (failPreviews) throw StateError('Preview unavailable');
    if (room.key == 'community' && pendingPreview != null) {
      if (previewStarted?.isCompleted == false) previewStarted!.complete();
      return pendingPreview!.future;
    }
    return previews[room.key];
  }
}

ChatMessageUiModel preview(
  String text, {
  String sender = 'student-1',
  bool admin = false,
}) => ChatMessageUiModel(
  id: text,
  senderId: sender,
  senderAlias: admin ? 'Department Admin' : 'Student 1',
  text: text,
  sentAt: DateTime.utc(2026, 12, 31, 10, 24),
  delivery: MessageDelivery.delivered,
  role: admin ? ChatSenderRole.departmentAdmin : ChatSenderRole.student,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('LibreFranklin');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(
        rootBundle.load(
          'assets/fonts/libre_franklin/LibreFranklin-$weight.ttf',
        ),
      );
    }
    await fonts.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  late PreviewActivity gateway;
  late MyReportsViewModel reports;
  late Map<String, String> storage;
  StudentActivityController controller() => StudentActivityController(
    studentId: 'account-a',
    reports: reports,
    gateway: gateway,
    read: (key) async => storage[key],
    write: (key, value) async {
      storage[key] = value;
    },
    pollInterval: const Duration(hours: 1),
  );
  setUp(() {
    gateway = PreviewActivity();
    storage = {};
    reports = MyReportsViewModel(currentStudentId: 'account-a', reports: []);
  });
  tearDown(() => reports.dispose());

  test(
    'previews preserve unread counts and never persist message content',
    () async {
      gateway.add('community', 1);
      gateway.add('community', 2);
      gateway.previews['community'] = preview(
        'Own latest',
        sender: 'account-a',
      );
      gateway.previews['facilities'] = preview('Admin reply', admin: true);
      final activity = controller();
      addTearDown(activity.dispose);
      await activity.ready;
      expect(activity.unreadFor('community'), 2);
      expect(activity.previewFor('community')!.senderId, 'account-a');
      expect(
        activity.previewFor('facilities')!.role,
        ChatSenderRole.departmentAdmin,
      );
      expect(activity.hasPreviewFor('security'), isTrue);
      expect(storage.values.join(), isNot(contains('Own latest')));
      expect(storage.values.join(), isNot(contains('Admin reply')));
      expect(gateway.latestStarted.isCompleted, isFalse);
    },
  );

  test('deleted previews and removed rooms clear; preview errors preserve counts and recover', () async {
    gateway.add('community', 1);
    gateway.previews['community'] = preview('Existing text');
    final activity = controller();
    addTearDown(activity.dispose);
    await activity.ready;
    gateway.failPreviews = true;
    gateway.add('community', 2);
    await activity.refresh();
    expect(activity.previewError, isTrue);
    expect(activity.hasError, isFalse);
    expect(activity.unreadFor('community'), 2);
    expect(activity.previewFor('community')!.text, 'Existing text');
    gateway.failPreviews = false;
    gateway.previews['community'] = null;
    gateway.messages['community']!.clear();
    gateway.available.removeWhere((room) => room.key == 'facilities');
    await activity.refresh();
    expect(activity.previewError, isFalse);
    expect(activity.previewFor('community'), isNull);
    expect(activity.hasPreviewFor('community'), isTrue);
    expect(activity.hasPreviewFor('facilities'), isFalse);
    expect(activity.unreadFor('community'), 0);
  });

  test(
    'late preview after logout cannot publish into the disposed account',
    () async {
      gateway.previews['community'] = preview('Before logout');
      final activity = controller();
      await activity.ready;
      gateway.pendingPreview = Completer<ChatMessageUiModel?>();
      gateway.previewStarted = Completer<void>();
      final refresh = activity.refresh();
      await gateway.previewStarted!.future;
      activity.dispose();
      gateway.pendingPreview!.complete(preview('Late private message'));
      await refresh;
      expect(activity.previewFor('community')!.text, 'Before logout');
    },
  );

  for (final dark in [false, true]) {
    for (final language in ['en', 'ms', 'zh']) {
      testWidgets(
        'inbox previews keep rooms unread and icons navigable in $language dark=$dark',
        (tester) async {
          final enlarged = language != 'en';
          tester.view.physicalSize = enlarged
              ? const Size(320, 760)
              : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = enlarged
              ? 1.6
              : 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final auth = ChatTestAuth();
          addTearDown(auth.events.close);
          final chats = FakeStudentChatGateway();
          gateway.previews['community'] = preview(
            'Is the library walkway open?',
          );
          gateway.previews['facilities'] = preview(
            'The team will check the light.',
            admin: true,
          );
          for (var i = 1; i <= 3; i++) {
            gateway.add('community', i);
          }
          gateway.add('facilities', 4);
          gateway.add('facilities', 5);
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('student-preview'),
              child: MyApp(
                auth: auth,
                chatGateway: chats,
                reportsGateway: ReportsFake(),
                activityGateway: gateway,
                initialPreferences: StudentPreferenceSnapshot(
                  locale: Locale(language),
                  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                ),
                accountPreferences: (id) => StudentPreferences(
                  studentId: id,
                  readString: (key) async => storage[key],
                  writeString: (key, value) async {
                    storage[key] = value;
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('nav-chat')));
          await tester.pumpAndSettle();
          expect(chats.opened, isEmpty);
          expect(
            tester
                .widget<UnreadBadge>(
                  find.byKey(const ValueKey('chat-unread-badge')),
                )
                .count,
            5,
          );
          final community = tester.widget<ChatDestinationTile>(
            find.byKey(const ValueKey('student-group-tab')),
          );
          expect(community.unreadCount, 3);
          expect(community.subtitle, contains('Is the library walkway open?'));
          final facilities = tester.widget<ChatDestinationTile>(
            find.byKey(const ValueKey('support-department-facilities')),
          );
          expect(facilities.unreadCount, 2);
          expect(
            facilities.subtitle,
            contains('The team will check the light.'),
          );
          if (!enlarged)
            await capturePreview(
              tester,
              'redesigned_chat_inbox_${dark ? "dark" : "light"}',
            );
          final security = find.byKey(
            const ValueKey('support-department-security'),
          );
          await tester.ensureVisible(security);
          await tester.pumpAndSettle();
          await tester.tap(security);
          await tester.pumpAndSettle();
          expect(chats.opened, [SupportDepartment.security]);
          expect(
            find.byKey(const ValueKey('chat-room-header')),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('chat-input')), findsOneWidget);
          expect(find.byType(PopupMenuButton), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
