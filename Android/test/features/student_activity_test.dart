import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/data/student_reports_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/models/report_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/data/local_notification_service.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/data/student_activity_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/models/student_popup_event.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/view_models/student_activity_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/notifications/widgets/unread_badge.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/widgets/chat_destination_tile.dart';

import 'support/fake_student_chat.dart';

import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';

import 'student_chat_ui_test.dart' show ChatTestAuth;

final submitted = DateTime.utc(2026, 12, 30, 9);
final resolvedAt = DateTime.utc(2026, 12, 31, 3, 17, 42, 123);
String uuid(int i) =>
    '00000000-0000-0000-0000-${i.toString().padLeft(12, '0')}';
MessagePosition position(int i, {DateTime? at}) =>
    MessagePosition(at ?? DateTime.utc(2026, 12, 31, 10, i), uuid(i));
ReportUiModel report({String owner = 'account-a', bool updated = true}) =>
    ReportUiModel(
      id: 'R-0123',
      databaseId: 'report-a',
      studentId: owner,
      title: 'Broken walkway light',
      categoryKey: 'facilities',
      location: 'Library',
      description: 'Light is broken',
      createdAt: submitted,
      submittedAt: submitted,
      status: updated ? ReportStatus.resolved : ReportStatus.pending,
      updates: [
        ReportUpdate(
          at: submitted,
          status: ReportStatus.pending,
          note: 'Report received for review.',
        ),
        if (updated)
          ReportUpdate(
            at: resolvedAt,
            status: ReportStatus.resolved,
            note: 'Light repaired',
          ),
      ],
    );

class ActivityFake extends StudentActivityGateway {
  final available = [
    const ActivityRoom('community-id', 'community'),
    const ActivityRoom('facilities-id', 'facilities'),
    const ActivityRoom('security-id', 'security'),
  ];
  final messages = <String, List<({MessagePosition p, String sender})>>{};
  bool fail = false;
  int cancelled = 0, watches = 0;
  void Function()? changed;
  Completer<MessagePosition?>? pendingLatest;
  final latestStarted = Completer<void>();
  void add(String key, int i, {String sender = 'other', DateTime? at}) {
    messages.putIfAbsent(key, () => []).add((
      p: position(i, at: at),
      sender: sender,
    ));
  }

  @override
  Future<List<ActivityRoom>> rooms(String id) async {
    if (fail) throw StateError('Offline');
    return available;
  }

  @override
  Future<MessagePosition?> latestIncoming(String id, ActivityRoom room) async {
    if (!latestStarted.isCompleted) latestStarted.complete();
    if (pendingLatest != null) return pendingLatest!.future;
    final positions =
        messages[room.key]
            ?.where((m) => m.sender != id)
            .map((m) => m.p)
            .toList() ??
        [];
    positions.sort();
    return positions.isEmpty ? null : positions.last;
  }

  @override
  Future<int> unread(
    String id,
    ActivityRoom room,
    MessagePosition? after,
  ) async =>
      messages[room.key]
          ?.where(
            (m) =>
                m.sender != id && (after == null || m.p.compareTo(after) > 0),
          )
          .length ??
      0;
  @override
  Future<void> Function() watch(String id, void Function() onChanged) {
    watches++;
    changed = onChanged;
    return () async {
      cancelled++;
    };
  }
}

class ReportsFake extends StudentReportsGateway {
  List<ReportUiModel> records = [];
  @override
  Future<List<ReportUiModel>> load(String id) async => records;
}

Future<void> flush() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ActivityFake gateway;
  late MyReportsViewModel reports;
  late Map<String, String> storage;
  StudentActivityController make({
    String id = 'account-a',
    Future<void> Function(String, String)? writer,
  }) => StudentActivityController(
    studentId: id,
    reports: reports,
    gateway: gateway,
    read: (key) async => storage[key],
    write:
        writer ??
        (key, value) async {
          storage[key] = value;
        },
    pollInterval: const Duration(hours: 1),
  );
  setUp(() {
    gateway = ActivityFake();
    storage = {};
    reports = MyReportsViewModel(currentStudentId: 'account-a', reports: []);
  });
  tearDown(() => reports.dispose());

  test('only report updates notify; own account, actual server timestamp and notes are retained', () async {
    reports.addSubmittedReport(report(updated: false));
    final a = make();
    await a.ready;
    addTearDown(a.dispose);
    expect(a.notifications, isEmpty);
    reports.addSubmittedReport(report());
    expect(a.notifications.length, 1);
    expect(a.notifications.single.update.at, resolvedAt);
    expect(a.notifications.single.update.note, 'Light repaired');
    expect(a.unreadNotifications, 1);
    a.markNotificationsRead(a.notifications);
    await flush();
    expect(a.unreadNotifications, 0);
    expect(a.notifications.length, 1);
    expect(storage.keys.single, contains('account-a'));
    expect(storage.values.single, isNot(contains('Light repaired')));
  });
  test(
    'same-status staff notes notify and initial acknowledgements do not',
    () async {
      reports = MyReportsViewModel(
        currentStudentId: 'account-a',
        reports: [
          ReportUiModel(
            id: 'R2',
            studentId: 'account-a',
            title: 'Issue',
            categoryKey: 'facilities',
            location: 'Library',
            description: 'Issue',
            createdAt: submitted,
            submittedAt: submitted,
            status: ReportStatus.pending,
            updates: [
              ReportUpdate(
                at: submitted,
                status: ReportStatus.pending,
                note: 'Received',
              ),
              ReportUpdate(
                at: resolvedAt,
                status: ReportStatus.pending,
                note: 'Inspection arranged',
              ),
              ReportUpdate(
                at: resolvedAt,
                status: ReportStatus.pending,
                note: 'Inspection arranged',
              ),
            ],
          ),
          report(owner: 'someone-else'),
        ],
      );
      final a = make();
      await a.ready;
      addTearDown(a.dispose);
      expect(a.notifications.length, 1);
      expect(a.notifications.single.update.note, 'Inspection arranged');
    },
  );
  test('aggregates all existing rooms, excludes own sends and supports over one message page', () async {
    for (var i = 1; i <= 135; i++) gateway.add('community', i);
    gateway.add('community', 136, sender: 'account-a');
    gateway.add('facilities', 1);
    gateway.add('security', 1);
    final a = make();
    await a.ready;
    addTearDown(a.dispose);
    expect(a.unreadFor('community'), 135);
    expect(a.unreadChats, 137);
  });
  test('opening one conversation clears only that room; future closed-room messages restore its badge', () async {
    gateway.add('community', 1);
    gateway.add('facilities', 2);
    final a = make();
    await a.ready;
    addTearDown(a.dispose);
    a.openRoom('community');
    await flush();
    expect(a.unreadFor('community'), 0);
    expect(a.unreadFor('facilities'), 1);
    gateway.add('community', 3);
    await a.refresh();
    expect(a.unreadFor('community'), 0);
    a.closeRoom();
    gateway.add('community', 4);
    await a.refresh();
    expect(a.unreadFor('community'), 1);
    expect(a.unreadChats, 2);
  });
  test('open conversation never consumes backend messages not yet loaded on screen', () async {
    gateway.add('community', 1);
    gateway.add('community', 2);
    final a = make();
    await a.ready;
    addTearDown(a.dispose);
    a.openRoom(
      'community',
      readDisplayedOnly: true,
      displayedThrough: position(1),
    );
    await flush();
    expect(a.unreadFor('community'), 1);
    a.openRoom(
      'community',
      readDisplayedOnly: true,
      displayedThrough: position(2),
    );
    await flush();
    expect(a.unreadFor('community'), 0);
  });
  test('same-time messages use ID as tie breaker and read markers persist across restart', () async {
    final t = DateTime.utc(2026, 12, 31);
    gateway.add('community', 1, at: t);
    var a = make();
    await a.ready;
    a.openRoom('community');
    await flush();
    a.closeRoom();
    a.dispose();
    gateway.add('community', 2, at: t);
    a = make();
    await a.ready;
    addTearDown(a.dispose);
    expect(a.unreadFor('community'), 1);
    expect(a.unreadFor('facilities'), 0);
  });
  test(
    'closing during an outstanding read does not consume unseen messages',
    () async {
      gateway.add('community', 1);
      final a = make();
      await a.ready;
      addTearDown(a.dispose);
      gateway.pendingLatest = Completer();
      a.openRoom('community');
      await gateway.latestStarted.future;
      a.closeRoom();
      gateway.pendingLatest!.complete(position(1));
      await flush();
      expect(a.unreadChats, 1);
    },
  );
  test('read state and notifications are scoped to the account', () async {
    reports.addSubmittedReport(report());
    gateway.add('community', 1);
    var a = make();
    await a.ready;
    a.openRoom('community');
    await flush();
    a.markNotificationsRead(a.notifications);
    await flush();
    a.dispose();
    a = make(id: 'account-b');
    await a.ready;
    addTearDown(a.dispose);
    expect(a.notifications, isEmpty);
    expect(a.unreadChats, 1);
  });
  test('failed refresh keeps previous badges; deletions and recovery recalculate exact counts', () async {
    gateway.add('community', 1);
    gateway.add('facilities', 2);
    final a = make();
    await a.ready;
    addTearDown(a.dispose);
    gateway.fail = true;
    await a.refresh();
    expect(a.hasError, true);
    expect(a.unreadChats, 2);
    gateway.fail = false;
    gateway.messages['community']!.clear();
    await a.refresh();
    expect(a.hasError, false);
    expect(a.unreadChats, 1);
  });
  test('background messages stay unread until foreground; subscriptions stop on disposal', () async {
    gateway.add('community', 1);
    final a = make();
    await a.ready;
    a.openRoom('community');
    await flush();
    expect(a.unreadChats, 0);
    a.didChangeAppLifecycleState(AppLifecycleState.paused);
    gateway.add('community', 2);
    await a.refresh();
    expect(gateway.cancelled, 1);
    a.closeRoom();
    a.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await flush();
    expect(a.unreadChats, 1);
    expect(gateway.watches, 2);
    a.dispose();
    await flush();
    expect(gateway.cancelled, 2);
  });
  test('corrupt device state does not hide unread messages, failed writes are visible', () async {
    storage['campussafe.student.account-a.activity.v1'] = 'broken';
    gateway.add('community', 1);
    final a = make(writer: (k, v) async => throw StateError('Storage full'));
    await a.ready;
    addTearDown(a.dispose);
    expect(a.storageError, true);
    expect(a.unreadChats, 1);
    a.openRoom('community');
    await flush();
    expect(a.storageError, true);
  });
  test('late fetch after logout cannot publish state', () async {
    gateway.add('community', 1);
    final a = make();
    await a.ready;
    gateway.pendingLatest = Completer();
    a.openRoom('community');
    await gateway.latestStarted.future;
    var notifications = 0;
    a.addListener(() => notifications++);
    a.dispose();
    gateway.pendingLatest!.complete(position(1));
    await flush();
    expect(notifications, 0);
  });

  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'bell, notification timestamps and per-room badges work in $language',
      (tester) async {
        tester.view.physicalSize = language == 'zh'
            ? const Size(320, 760)
            : const Size(390, 844);
        tester.platformDispatcher.textScaleFactorTestValue = language == 'zh'
            ? 1.6
            : 1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = ChatTestAuth();
        final chats = FakeStudentChatGateway();
        final history = ReportsFake();
        gateway.add('community', 1);
        gateway.add('facilities', 2);
        gateway.add('security', 3);
        history.records = [report()];
        for (final m in gateway.messages['community']!) {
          chats.community.records.add(
            ChatMessageUiModel(
              id: m.p.id,
              senderId: m.sender,
              senderAlias: 'Student 1',
              text: 'A message',
              sentAt: m.p.at,
            ),
          );
        }
        chats.departments[SupportDepartment.facilities] = FakeChatRoom();
        for (final m in gateway.messages['facilities']!) {
          chats.departments[SupportDepartment.facilities]!.records.add(
            ChatMessageUiModel(
              id: m.p.id,
              senderId: m.sender,
              senderAlias: 'Admin',
              text: 'Support reply',
              sentAt: m.p.at,
            ),
          );
        }
        await tester.pumpWidget(
          MyApp(
            auth: auth,
            reportsGateway: history,
            chatGateway: chats,
            activityGateway: gateway,
            initialPreferences: StudentPreferenceSnapshot(
              locale: Locale(language),
              themeMode: language == 'en' ? ThemeMode.light : ThemeMode.dark,
            ),
            accountPreferences: (id) => StudentPreferences(
              studentId: id,
              readString: (k) async => storage[k],
              writeString: (k, v) async {
                storage[k] = v;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<UnreadBadge>(
                find.byKey(const ValueKey('chat-unread-badge')),
              )
              .count,
          3,
        );
        await tester.tap(find.byKey(const ValueKey('student-notifications')));
        await tester.pumpAndSettle();
        final s = CampusStrings(Locale(language));
        expect(find.textContaining('R-0123'), findsOneWidget);
        expect(find.text('Report received for review.'), findsNothing);
        expect(find.text('Light repaired'), findsOneWidget);
        expect(find.textContaining('UTC'), findsOneWidget);
        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav-chat')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<UnreadBadge>(
                find.byKey(const ValueKey('chat-unread-badge')),
              )
              .count,
          3,
        );
        expect(
          tester
              .widget<ChatDestinationTile>(
                find.byKey(const ValueKey('student-group-tab')),
              )
              .unreadCount,
          1,
        );
        expect(
          tester
              .widget<ChatDestinationTile>(
                find.byKey(const ValueKey('support-department-facilities')),
              )
              .unreadCount,
          1,
        );
        expect(
          chats.opened,
          isEmpty,
        ); // Badges must not create support conversations.
        await tester.tap(find.byKey(const ValueKey('student-group-tab')));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<UnreadBadge>(
                find.byKey(const ValueKey('chat-unread-badge')),
              )
              .count,
          2,
        );
        await tester.tap(
          find.byKey(const ValueKey('support-department-facilities')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton).first);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<UnreadBadge>(
                find.byKey(const ValueKey('chat-unread-badge')),
              )
              .count,
          1,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await auth.events.close();
        expect(s.t('notifications'), isNot(contains('?')));
      },
    );
  }
  testWidgets(
    'live report changes and missed-event polling refresh notifications using server time',
    (tester) async {
      final auth = ChatTestAuth();
      final history = ReportsFake();
      history.records = [report(updated: false)];
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          reportsGateway: history,
          activityGateway: gateway,
          accountPreferences: (id) => StudentPreferences(
            studentId: id,
            readString: (k) async => null,
            writeString: (k, v) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      UnreadBadge bell() => tester.widget<UnreadBadge>(
        find.descendant(
          of: find.byKey(const ValueKey('student-notifications')),
          matching: find.byType(UnreadBadge),
        ),
      );
      expect(bell().count, 0);
      history.records = [report()];
      gateway.add('community', 1);
      gateway.changed!();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(bell().count, 1);
      expect(
        tester
            .widget<UnreadBadge>(
              find.byKey(const ValueKey('chat-unread-badge')),
            )
            .count,
        1,
      );
      gateway.add(
        'security',
        2,
      ); // No websocket callback: polling catches the missed event.
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<UnreadBadge>(
              find.byKey(const ValueKey('chat-unread-badge')),
            )
            .count,
        2,
      );
      await tester.tap(find.byKey(const ValueKey('student-notifications')));
      await tester.pumpAndSettle();
      expect(find.textContaining('R-0123'), findsOneWidget);
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();
      expect(bell().count, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await auth.events.close();
    },
  );
  testWidgets('empty notifications and large-count badge remain readable', (
    tester,
  ) async {
    final auth = ChatTestAuth();
    final history = ReportsFake();
    history.records = [report(updated: false)];
    for (var i = 1; i <= 120; i++) gateway.add('community', i);
    await tester.pumpWidget(
      MyApp(
        auth: auth,
        reportsGateway: history,
        activityGateway: gateway,
        accountPreferences: (id) => StudentPreferences(
          studentId: id,
          readString: (k) async => null,
          writeString: (k, v) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('99+'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('student-notifications')));
    await tester.pumpAndSettle();
    expect(find.text('No new notifications'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await auth.events.close();
  });

  testWidgets(
    'live report & chat updates show popup banner and trigger OS notifier without startup spam',
    (tester) async {
      final auth = ChatTestAuth();
      final history = ReportsFake();
      // Pre-existing unread report & chat message should NOT pop up on startup.
      history.records = [report(updated: false)];
      gateway.add('community', 1);

      final osAlerts = <({int id, String title, String body})>[];
      var permissionCalls = 0;
      final notifier = _FakeSystemNotifier(
        onPermission: () => permissionCalls++,
        onShow: (id, title, body) =>
            osAlerts.add((id: id, title: title, body: body)),
      );

      await tester.pumpWidget(
        MyApp(
          auth: auth,
          reportsGateway: history,
          activityGateway: gateway,
          systemNotifier: notifier,
          accountPreferences: (id) => StudentPreferences(
            studentId: id,
            readString: (k) async => null,
            writeString: (k, v) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(permissionCalls, 1);
      expect(find.byKey(const ValueKey('student-notification-popup')), findsNothing);
      expect(osAlerts, isEmpty);

      // 1) New live report status transition pops up both in-app banner & OS notifier.
      history.records = [report(updated: true)];
      gateway.changed!();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('student-notification-popup')),
        findsOneWidget,
      );
      expect(osAlerts, hasLength(1));
      expect(osAlerts.last.title, contains('R-0123'));

      // Tapping the report popup opens ReportDetailsPage and dismisses the banner.
      await tester.tap(find.byKey(const ValueKey('student-notification-popup')));
      await tester.pumpAndSettle();
      expect(find.text('Broken walkway light'), findsWidgets);
      expect(find.byKey(const ValueKey('student-notification-popup')), findsNothing);

      // Return to Home tab.
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();

      // 2) New incoming chat message triggers chat popup & OS notifier.
      gateway.add('security', 2);
      gateway.changed!();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('student-notification-popup')),
        findsOneWidget,
      );
      expect(osAlerts, hasLength(2));
      expect(osAlerts.last.title, 'Security Support');

      // Dismiss cleanly via close button.
      await tester.tap(
        find.byKey(const ValueKey('dismiss-notification-popup')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('student-notification-popup')), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await auth.events.close();
    },
  );

  test('chat popup is suppressed when the room is already open', () async {
    final reports = MyReportsViewModel(
      currentStudentId: 'account-a',
      reports: const [],
    );
    final controller = StudentActivityController(
      studentId: 'account-a',
      reports: reports,
      gateway: gateway,
      read: (_) async => null,
      write: (_, __) async {},
    );
    final emitted = <StudentPopupEvent>[];
    final sub = controller.popups.listen(emitted.add);

    await controller.ready;
    expect(emitted, isEmpty);

    // Open 'facilities' room, then receive a new message there -> suppressed!
    controller.openRoom('facilities');
    await Future<void>.delayed(Duration.zero);
    gateway.add('facilities', 1);
    await controller.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(emitted, isEmpty);

    // Message in a different room ('security') -> emits popup!
    gateway.add('security', 2);
    await controller.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(emitted, hasLength(1));
    expect(emitted.single.kind, StudentPopupKind.chatMessage);
    expect(emitted.single.roomKey, 'security');

    await sub.cancel();
    controller.dispose();
    reports.dispose();
  });
}

class _FakeSystemNotifier implements StudentSystemNotifier {
  _FakeSystemNotifier({required this.onPermission, required this.onShow});

  final VoidCallback onPermission;
  final void Function(int id, String title, String body) onShow;

  @override
  Future<void> ensurePermission() async => onPermission();

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async => onShow(id, title, body);
}
