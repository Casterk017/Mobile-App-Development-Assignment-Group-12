import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/models/leaderboard_entry_ui_model.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/widgets/leaderboard_entry_tile.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/leaderboard/widgets/leaderboard_medal.dart';

import 'student_chat_ranking_design_test.dart' show ChatRankingDesignFixture;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_ui_test.dart' show capturePreview;

LeaderboardEntryUiModel row(
  int rank,
  String alias,
  int points,
  int contributions, {
  String? id,
}) => LeaderboardEntryUiModel(
  studentId: id ?? 'student-$rank',
  rank: rank,
  alias: alias,
  points: points,
  verifiedContributions: contributions,
);
List<LeaderboardEntryUiModel> preview() => [
  row(1, 'Cedar', 120, 9),
  row(2, 'River', 80, 7),
  row(3, 'Iris', 65, 6),
  row(4, 'Oak', 60, 5),
  row(5, 'Pine', 50, 4),
  row(6, 'Fern', 45, 3),
  row(7, 'Willow', 40, 3),
  row(8, 'Edmund', 35, 2, id: 'me'),
];
void rankings(
  ChatRankingDesignFixture fixture,
  List<LeaderboardEntryUiModel> records,
) => fixture.ranking.replaceRankings({
  for (final period in RankingPeriod.values) period: records,
});
void phone(WidgetTester tester, {double scale = 1}) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
    testWidgets(
      'sculpted podium preserves real ranks and a single own card in $brightness',
      (tester) async {
        phone(tester);
        final fixture = ChatRankingDesignFixture();
        addTearDown(fixture.dispose);
        rankings(fixture, preview());
        await tester.pumpWidget(fixture.app(brightness));
        await tester.pumpAndSettle();
        await tapKey(tester, 'nav-ranking');
        expect(find.byType(LeaderboardMedal), findsNWidgets(3));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('leaderboard-podium')),
            matching: find.text('CE'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('leaderboard-podium')),
            matching: find.text('RI'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('leaderboard-podium')),
            matching: find.text('IR'),
          ),
          findsOneWidget,
        );
        expect(find.text('#8'), findsOneWidget);
        expect(find.text('35 pts'), findsOneWidget);
        expect(find.byKey(const ValueKey('ranking-card-me')), findsOneWidget);
        await capturePreview(tester, 'ranking_sculpted_${brightness.name}');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ranking-list-toggle')),
          140,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        expect(
          find.byKey(const ValueKey('ranking-list-student-7')),
          findsNothing,
        );
        await tapKey(tester, 'ranking-list-toggle');
        await tester.scrollUntilVisible(
          find.text('Willow'),
          140,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        expect(find.text('Willow'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final brightness in Brightness.values) {
    for (final count in [1, 2]) {
      testWidgets(
        'stage remains visible with $count real contributors in $brightness',
        (tester) async {
          phone(tester);
          final fixture = ChatRankingDesignFixture();
          addTearDown(fixture.dispose);
          rankings(fixture, [
            row(1, 'Campus Fern', 60, 3, id: 'me'),
            if (count == 2) row(2, 'Caster', 40, 2),
          ]);
          await tester.pumpWidget(fixture.app(brightness));
          await tester.pumpAndSettle();
          await tapKey(tester, 'nav-ranking');
          expect(find.byType(LeaderboardMedal), findsNWidgets(count));
          expect(find.byKey(const ValueKey('podium-medal-1')), findsOneWidget);
          expect(find.byKey(const ValueKey('podium-medal-3')), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('current-student-ranking')),
              matching: find.text('60 pts'),
            ),
            findsOneWidget,
          );
          if (count == 2)
            await capturePreview(
              tester,
              'ranking_two_students_${brightness.name}',
            );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'missing first place and tied ranks are not invented or relabeled',
    (tester) async {
      phone(tester);
      final fixture = ChatRankingDesignFixture();
      addTearDown(fixture.dispose);
      rankings(fixture, [row(2, 'River', 80, 7), row(3, 'Iris', 65, 6)]);
      await tester.pumpWidget(fixture.app(Brightness.light));
      await tester.pumpAndSettle();
      await tapKey(tester, 'nav-ranking');
      expect(find.byType(LeaderboardMedal), findsNWidgets(2));
      expect(find.byKey(const ValueKey('podium-medal-1')), findsNothing);
      expect(find.byKey(const ValueKey('podium-medal-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('podium-medal-3')), findsOneWidget);
      rankings(fixture, [
        row(1, 'Cedar', 80, 7, id: 'a'),
        row(1, 'River', 80, 7, id: 'b'),
        row(3, 'Iris', 65, 6),
      ]);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('leaderboard-podium')),
          matching: find.text('#1'),
        ),
        findsNWidgets(2),
      );
      expect(find.text('#2'), findsNothing);
      expect(fixture.ranking.entries.map((entry) => entry.rank), [1, 1, 3]);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('rankings list expands, collapses and resets on period change', (
    tester,
  ) async {
    phone(tester);
    final fixture = ChatRankingDesignFixture();
    addTearDown(fixture.dispose);
    rankings(fixture, preview());
    await tester.pumpWidget(fixture.app(Brightness.light));
    await tester.pumpAndSettle();
    await tapKey(tester, 'nav-ranking');
    final scroll = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    Future<void> reveal(String key, double delta) async {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        delta,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();
    }

    await reveal('ranking-list-student-1', 120);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('ranking-list-student-1')),
        matching: find.text('120'),
      ),
      findsOneWidget,
    );
    await reveal('ranking-list-toggle', 120);
    expect(find.text('Show all rankings'), findsOneWidget);
    expect(find.byKey(const ValueKey('ranking-list-student-7')), findsNothing);
    await tapKey(tester, 'ranking-list-toggle');
    await reveal('ranking-list-me', 120);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('ranking-list-me')),
        matching: find.text('35'),
      ),
      findsOneWidget,
    );
    await reveal('ranking-list-toggle', 120);
    expect(find.text('Show less'), findsOneWidget);
    await tapKey(tester, 'ranking-list-toggle');
    await reveal('ranking-list-toggle', -100);
    expect(find.text('Show all rankings'), findsOneWidget);
    expect(find.byKey(const ValueKey('ranking-list-me')), findsNothing);
    await tapKey(tester, 'ranking-list-toggle');
    await tester.scrollUntilVisible(
      find.text('All time'),
      -140,
      scrollable: scroll,
    );
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    await reveal('ranking-list-toggle', 120);
    expect(find.text('Show all rankings'), findsOneWidget);
    expect(find.byKey(const ValueKey('ranking-list-me')), findsNothing);
    expect(tester.takeException(), isNull);
  });
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'long aliases and large scores remain readable with enlarged $language text',
      (tester) async {
        phone(tester, scale: 2);
        tester.view.physicalSize = const Size(320, 640);
        final fixture = ChatRankingDesignFixture(language: language);
        addTearDown(fixture.dispose);
        rankings(fixture, [
          row(1, 'Long campus safety contributor alias', 999999999, 999),
          row(100000, 'Current student alias', 888888888, 500, id: 'me'),
        ]);
        await tester.pumpWidget(fixture.app(Brightness.dark));
        await tester.pumpAndSettle();
        await tapKey(tester, 'nav-ranking');
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('current-student-ranking')),
          120,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('current-student-ranking')),
            matching: find.text('#100000'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(LeaderboardEntryTile), findsWidgets);
      },
    );
  }
}
