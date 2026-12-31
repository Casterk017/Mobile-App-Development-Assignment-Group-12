import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/app_theme.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/locale_controller.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/sign_in_page.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/sign_in/views/sign_up_page.dart';

import 'student_ui_test.dart' show capturePreview;

Widget host(
  Widget page, {
  String language = 'en',
  bool dark = false,
  double scale = 1,
}) => RepaintBoundary(
  key: const ValueKey('student-preview'),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: campusTheme(),
    darkTheme: campusTheme(brightness: Brightness.dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    locale: Locale(language),
    supportedLocales: LocaleController.supportedLocales,
    localizationsDelegates: const [
      CampusStrings.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: page,
  ),
);

SignUpPage signup() => SignUpPage(
  onRegister: ({
    required email,
    required password,
    required displayName,
    required publicAlias,
  }) async => true,
);

void main() {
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
  for (final dark in [false, true]) {
    for (final language in ['en', 'ms', 'zh']) {
      testWidgets(
        'auth layout and shield tick support keyboard, $language, dark=$dark',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpWidget(
            host(
              SignInPage(
                emailOnly: true,
                onSignIn: (_, _) async {},
                onCreateAccount: () {},
                onForgotPassword: () {},
              ),
              language: language,
              dark: dark,
              scale: 1.6,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.verified_user_outlined), findsOneWidget);
          await tester.enterText(
            find.byKey(const ValueKey('login-identifier')),
            'student@example.com',
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          await tester.ensureVisible(
            find.byKey(const ValueKey('login-password')),
          );
          await tester.pumpAndSettle();
          await capturePreview(tester, 'auth_keyboard_${language}_${dark}');
          expect(
            tester
                .getBottomRight(find.byKey(const ValueKey('login-password')))
                .dy,
            lessThanOrEqualTo(380),
          );
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpWidget(
            host(signup(), language: language, dark: dark, scale: 1.6),
          );
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.verified_user_outlined), findsOneWidget);
          expect(find.byType(TextFormField), findsNWidgets(5));
          tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const ValueKey('signup-confirm')),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getBottomRight(find.byKey(const ValueKey('signup-confirm')))
                .dy,
            lessThanOrEqualTo(380),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'capture matching account layouts with shield tick in both themes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          host(
            SignInPage(
              emailOnly: true,
              onCreateAccount: () {},
              onForgotPassword: () {},
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        await capturePreview(tester, 'auth_sign_in_${dark ? "dark" : "light"}');
        final loginCard = tester.getRect(
          find.byKey(const ValueKey('auth-form-card')),
        );
        expect(loginCard.center.dy, inInclusiveRange(844 * .45, 844 * .65));
        expect(loginCard.top, inInclusiveRange(844 * .28, 844 * .33));
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('auth-heading'))).dy,
          inInclusiveRange(844 * .14, 844 * .19),
        );
        await tester.pumpWidget(host(signup(), dark: dark));
        await tester.pumpAndSettle();
        await capturePreview(tester, 'auth_sign_up_${dark ? "dark" : "light"}');
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('auth-form-card'))).dy,
          inInclusiveRange(844 * .19, 844 * .25),
        );
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('auth-heading'))).dy,
          inInclusiveRange(844 * .09, 844 * .14),
        );
        expect(
          tester.getBottomRight(find.byKey(const ValueKey('signup-submit'))).dy,
          lessThanOrEqualTo(844),
        );
        expect(
          tester
              .getBottomRight(find.byKey(const ValueKey('signup-sign-in')))
              .dy,
          lessThanOrEqualTo(844),
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
