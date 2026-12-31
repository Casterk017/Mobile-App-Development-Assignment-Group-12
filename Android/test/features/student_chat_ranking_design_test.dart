import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_shell.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/models/chat_message_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/community_chat/view_models/community_chat_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/view_models/leaderboard_view_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/my_reports/view_models/my_reports_view_model.dart';

import 'student_chat_ui_test.dart' show tapKey;
import 'student_ui_test.dart' show capturePreview;

/// Preview records match the approved mockup; none are used by the app backend.
class ChatRankingDesignFixture {
  ChatRankingDesignFixture({String language = 'en'})
    : locale = LocaleController(initialLocale: Locale(language)) {
    final today = DateTime.now();
    DateTime time(int minute) =>
        DateTime(today.year, today.month, today.day, 10, minute);
    chat = CommunityChatViewModel(
      currentStudentId: 'me',
      currentAlias: 'Alex Tan',
      messages: [
        ChatMessageUiModel(
          id: 'student-first',
          senderId: 'student-1',
          senderAlias: 'Student 1',
          text: 'Please keep the library entrance clear.',
          sentAt: time(12),
          delivery: MessageDelivery.delivered,
        ),
        ChatMessageUiModel(
          id: 'admin-message',
          senderId: 'department-admin',
          senderAlias: 'Department Admin',
          text: 'For maintenance issues, please submit a report using the map pin.',
          sentAt: time(15),
          delivery: MessageDelivery.delivered,
          role: ChatSenderRole.departmentAdmin,
        ),
        ChatMessageUiModel(
          id: 'own-message',
          senderId: 'me',
          senderAlias: 'Alex Tan',
          text: 'Thanks! I will report the broken light near the entrance.',
          sentAt: time(18),
          delivery: MessageDelivery.delivered,
        ),
        ChatMessageUiModel(
          id: 'student-last',
          senderId: 'student-1',
          senderAlias: 'Student 1',
          text: 'Thank you for helping.',
          sentAt: time(19),
          delivery: MessageDelivery.delivered,
        ),
      ],
    );
    final entries = [
      for (var rank = 1; rank <= 8; rank++)
        LeaderboardEntryUiModel(
          studentId: rank == 8 ? 'me' : 'student-$rank',
          rank: rank,
          alias: rank == 8 ? 'Alex Tan' : 'Student $rank',
          points: [120, 80, 65, 60, 55, 50, 45, 35][rank - 1],
          verifiedContributions: 1,
        ),
    ];
    ranking = LeaderboardViewModel(
      currentStudentId: 'me',
      rankings: {
        RankingPeriod.monthly: entries,
        RankingPeriod.allTime: entries,
      },
    );
  }
  final LocaleController locale;
  final reports = MyReportsViewModel(currentStudentId: 'me', reports: []);
  final support = CommunityChatViewModel(
    currentStudentId: 'me',
    currentAlias: 'Alex Tan',
    messages: [],
  );
  late final CommunityChatViewModel chat;
  late final LeaderboardViewModel ranking;
  Widget app(Brightness brightness) => RepaintBoundary(
    key: const ValueKey('student-preview'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: campusTheme(brightness: brightness),
      locale: locale.locale,
      supportedLocales: LocaleController.supportedLocales,
      localizationsDelegates: const [
        CampusStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: StudentShell(
        username: 'Alex Tan',
        localeController: locale,
        reportsViewModel: reports,
        chatViewModel: chat,
        adminChatViewModel: support,
        leaderboardViewModel: ranking,
      ),
    ),
  );
  void dispose() {
    locale.dispose();
    reports.dispose();
    support.dispose();
    chat.dispose();
    ranking.dispose();
  }
}

void main() {
  setUpAll(() async {
    final font = FontLoader('LibreFranklin');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      font.addFont(
        rootBundle.load(
          'assets/fonts/libre_franklin/LibreFranklin-$weight.ttf',
        ),
      );
    }
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final brightness in Brightness.values) {
    testWidgets('approved chat and ranking composition in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = ChatRankingDesignFixture();
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app(brightness));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-chat');
      expect(find.text('Campus community'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('chat-admin-label-admin-message')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('chat-avatar-student-last')),
        findsOneWidget,
      );
      final own = find.byKey(const ValueKey('chat-bubble-own-message'));
      expect(
        find.descendant(of: own, matching: find.text('10:18 AM')),
        findsOneWidget,
      );
      expect(find.byType(PopupMenuButton), findsNothing);
      await capturePreview(
        tester,
        'approved_community_refresh_${brightness.name}',
      );
      await tapKey(tester, 'nav-ranking');
      expect(find.text('Top contributors'), findsOneWidget);
      expect(find.text('#8'), findsOneWidget);
      expect(find.text('YOUR POSITION'), findsOneWidget);
      expect(find.text('35 pts'), findsOneWidget);
      await capturePreview(
        tester,
        'approved_ranking_refresh_${brightness.name}',
      );
      expect(tester.takeException(), isNull);
    });
    for (final language in ['en', 'ms', 'zh']) {
      testWidgets(
        'chat and ranking at 320px with enlarged $language $brightness text',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 1.6;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final fixture = ChatRankingDesignFixture(language: language);
          addTearDown(fixture.dispose);
          await tester.pumpWidget(fixture.app(brightness));
          await tester.pumpAndSettle();
          await tapKey(tester, 'nav-chat');
          await tapKey(tester, 'chat-input');
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          await tester.pumpAndSettle();
          expect(
            tester.getBottomRight(find.byKey(const ValueKey('chat-input'))).dy,
            lessThanOrEqualTo(380),
          );
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          await tapKey(tester, 'nav-ranking');
          expect(
            find.byKey(const ValueKey('leaderboard-podium')),
            findsOneWidget,
          );
          final row = find.byKey(const ValueKey('current-student-ranking'));
          await tester.scrollUntilVisible(
            row,
            160,
            scrollable: find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
          );
          expect(find.textContaining('#8'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
