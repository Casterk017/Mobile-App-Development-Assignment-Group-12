import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_bottom_navigation.dart';

void main() {
  for (final reducedMotion in [false, true]) {
    testWidgets(
      'navigation selects destinations and moves in both directions, reduced motion $reducedMotion',
      (tester) async {
        int selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reducedMotion),
              child: StatefulBuilder(
                builder: (context, setState) => Scaffold(
                  body: Center(child: Text('Page $selected')),
                  bottomNavigationBar: StudentBottomNavigation(
                    selectedIndex: selected,
                    onSelected: (index) => setState(() => selected = index),
                    labels: const ['Home', 'My reports', 'Chat', 'Ranking'],
                  ),
                ),
              ),
            ),
          ),
        );
        final selection = find.byKey(
          const ValueKey('student-navigation-selection'),
        );
        final start = tester.getTopLeft(selection).dx;
        await tester.tap(find.byKey(const ValueKey('nav-ranking')));
        await tester.pump();
        expect(find.text('Page 3'), findsOneWidget);
        if (!reducedMotion) {
          await tester.pump(const Duration(milliseconds: 160));
          final middle = tester.getTopLeft(selection).dx;
          expect(middle, greaterThan(start));
          expect(
            middle,
            lessThan(
              tester.getTopLeft(find.byKey(const ValueKey('nav-ranking'))).dx,
            ),
          );
        }
        await tester.pumpAndSettle();
        final right = tester.getTopLeft(selection).dx;
        expect(
          right,
          closeTo(
            tester.getTopLeft(find.byKey(const ValueKey('nav-ranking'))).dx,
            .01,
          ),
        );
        await tester.tap(find.byKey(const ValueKey('nav-reports')));
        await tester.pump();
        if (!reducedMotion) {
          await tester.pump(const Duration(milliseconds: 160));
          expect(tester.getTopLeft(selection).dx, lessThan(right));
          expect(
            tester.getTopLeft(selection).dx,
            greaterThan(
              tester.getTopLeft(find.byKey(const ValueKey('nav-reports'))).dx,
            ),
          );
        }
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(selection).dx,
          closeTo(
            tester.getTopLeft(find.byKey(const ValueKey('nav-reports'))).dx,
            .01,
          ),
        );
        expect(find.text('Page 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
