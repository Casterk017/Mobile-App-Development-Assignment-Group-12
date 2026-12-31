import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/data/student_profile_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/views/edit_profile_page.dart';

import 'student_auth_test.dart' show FakeAuth, student;
import 'student_chat_ui_test.dart' show tapKey;

ProfileModel renamed(String name, {String id = 'account-a'}) => ProfileModel(
  id: id,
  email: 'student@example.test',
  displayName: name,
  publicAlias: 'Campus Owl',
  role: UserRole.user,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class FakeProfileGateway implements StudentProfileGateway {
  final names = <String>[];
  bool fail = false;
  Completer<ProfileModel>? pending;
  @override
  Future<ProfileModel> saveName(String id, String name) async {
    names.add(name);
    if (fail) throw StateError('offline');
    return pending == null ? renamed(name, id: id) : pending!.future;
  }
}

class FakeUser implements User {
  @override
  String get id => 'account-a';
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class ProfileService extends AuthService {
  String? receivedName;
  String? receivedAlias;
  String returnedId = 'account-a';
  @override
  User? get currentUser => FakeUser();
  @override
  Future<ProfileModel> updateMyProfile({
    String? displayName,
    String? publicAlias,
    String? avatarUrl,
    bool clearAvatar = false,
  }) async {
    receivedName = displayName;
    receivedAlias = publicAlias;
    return renamed(displayName!, id: returnedId);
  }
}

Future<void> edit(WidgetTester tester, String name) async {
  await tapKey(tester, 'student-settings');
  await tapKey(tester, 'edit-profile');
  await tester.enterText(
    find.byKey(const ValueKey('profile-name-input')),
    name,
  );
}

void main() {
  test('adapter sends only a trimmed display name, preserves alias, rejects wrong session and returned identity', () async {
    final service = ProfileService();
    final gateway = SupabaseStudentProfileGateway(service: service);
    final saved = await gateway.saveName('account-a', '  New Name  ');
    expect(saved.displayName, 'New Name');
    expect(service.receivedName, 'New Name');
    expect(service.receivedAlias, isNull);
    await expectLater(
      gateway.saveName('account-b', 'Wrong account'),
      throwsStateError,
    );
    await expectLater(
      gateway.saveName('account-a', 'Bad\nName'),
      throwsStateError,
    );
    service.returnedId = 'account-b';
    await expectLater(gateway.saveName('account-a', 'Name'), throwsStateError);
  });
  late FakeAuth auth;
  late FakeProfileGateway gateway;
  late Map<String, String> values;
  late bool failLocal;
  StudentPreferences preferences(String id) => StudentPreferences(
    studentId: id,
    readString: (key) async => values[key],
    writeString: (key, value) async {
      if (failLocal) throw StateError('storage');
      values[key] = value;
    },
  );
  setUp(() {
    auth = FakeAuth()..restored = student();
    gateway = FakeProfileGateway();
    values = {};
    failLocal = false;
  });
  tearDown(() async {
    await auth.events.close();
  });
  testWidgets(
    'name saves remotely, device fields stay local, server name overrides cached name on restart',
    (tester) async {
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          profileGateway: gateway,
          accountPreferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await edit(tester, 'New Name');
      await tester.enterText(
        find.byKey(const ValueKey('profile-phone-input')),
        '+60 12 345 6789',
      );
      await tester.enterText(
        find.byKey(const ValueKey('profile-programme-input')),
        'Computer Science',
      );
      await tapKey(tester, 'save-profile');
      expect(gateway.names, ['New Name']);
      expect(find.byType(EditProfilePage), findsNothing);
      final saved = await preferences('account-a').load();
      expect(saved.profile!.phone, '+60 12 345 6789');
      expect(saved.displayName, 'New Name');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      auth.restored = renamed('Server Name');
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          profileGateway: gateway,
          accountPreferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Server Name'), findsOneWidget);
      expect(find.text('New Name'), findsNothing);
      await edit(tester, 'Server Name');
      final field = tester.widget<TextFormField>(
        find.byKey(const ValueKey('profile-phone-input')),
      );
      expect(field.controller!.text, '+60 12 345 6789');
    },
  );
  testWidgets(
    'backend failure keeps edits and retry saves; changing local details does not update backend name',
    (tester) async {
      gateway.fail = true;
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          profileGateway: gateway,
          accountPreferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await edit(tester, 'Retry Name');
      await tapKey(tester, 'save-profile');
      expect(
        find.text('Could not save your profile. Please try again.'),
        findsOneWidget,
      );
      expect(values, isEmpty);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('profile-name-input')),
            )
            .controller!
            .text,
        'Retry Name',
      );
      gateway.fail = false;
      await tapKey(tester, 'save-profile');
      expect(find.byType(EditProfilePage), findsNothing);
      await tapKey(tester, 'edit-profile');
      await tester.enterText(
        find.byKey(const ValueKey('profile-programme-input')),
        'Engineering',
      );
      await tapKey(tester, 'save-profile');
      expect(gateway.names, ['Retry Name', 'Retry Name']);
    },
  );
  testWidgets(
    'storage failure after remote confirmation is explained and retry does not resend the name',
    (tester) async {
      failLocal = true;
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          profileGateway: gateway,
          accountPreferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await edit(tester, 'Confirmed Name');
      await tapKey(tester, 'save-profile');
      expect(
        find.text(
          'Your account name is up to date, but device details could not be saved. Please retry.',
        ),
        findsOneWidget,
      );
      expect(gateway.names, ['Confirmed Name']);
      failLocal = false;
      await tapKey(tester, 'save-profile');
      expect(gateway.names, ['Confirmed Name']);
      expect(find.byType(EditProfilePage), findsNothing);
    },
  );
  testWidgets(
    'late save after logout never writes local preferences or opens private UI',
    (tester) async {
      gateway.pending = Completer<ProfileModel>();
      await tester.pumpWidget(
        MyApp(
          auth: auth,
          profileGateway: gateway,
          accountPreferences: preferences,
        ),
      );
      await tester.pumpAndSettle();
      await edit(tester, 'Late Name');
      await tester.ensureVisible(find.byKey(const ValueKey('save-profile')));
      await tester.tap(find.byKey(const ValueKey('save-profile')));
      await tester.pump();
      auth.events.add(null);
      await tester.pumpAndSettle();
      gateway.pending!.complete(renamed('Late Name'));
      await tester.pumpAndSettle();
      expect(values, isEmpty);
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(find.text('Late Name'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unconnected profile gateway fails clearly instead of claiming device-only name is synced',
    (tester) async {
      await tester.pumpWidget(
        MyApp(auth: auth, accountPreferences: preferences),
      );
      await tester.pumpAndSettle();
      await edit(tester, 'Unsaved Name');
      await tapKey(tester, 'save-profile');
      expect(
        find.text('Profile updates are not connected. Please try again later.'),
        findsOneWidget,
      );
      expect(values, isEmpty);
    },
  );
}
