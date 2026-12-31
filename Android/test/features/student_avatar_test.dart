import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app_development_assignment_group_12/Database/database.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/UserDashboard.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/app/student_preferences.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/data/student_avatar_gateway.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/models/student_avatar_photo.dart';
import 'package:mobile_app_development_assignment_group_12/UserDashboard/features/profile/widgets/student_profile_avatar.dart';

import 'student_auth_test.dart' show FakeAuth;
import 'student_chat_ui_test.dart' show tapKey;
import 'student_profile_gateway_test.dart' show FakeProfileGateway, FakeUser;
import 'student_report_camera_test.dart' show RecordingImagePicker;

const photoUrl = 'https://example.test/profile-avatars/account-a/avatar_1.png';
const replacementUrl =
    'https://example.test/profile-avatars/account-a/avatar_2.png';
Uint8List png() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg6HABAAFYAM2Vg9d7AAAAAElFTkSuQmCC',
);
StudentAvatarPhoto photo() =>
    StudentAvatarPhoto(name: 'profile.png', bytes: png());
ProfileModel record({String? avatar, String id = 'account-a'}) => ProfileModel(
  id: id,
  email: 'student@example.test',
  displayName: 'Test Student',
  publicAlias: 'Owl',
  role: UserRole.user,
  avatarUrl: avatar,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class AvatarPicker implements StudentAvatarPicker {
  StudentAvatarPhoto? selected = photo();
  int calls = 0;
  Object? error;
  StudentAvatarSource? source;
  @override
  Future<StudentAvatarPhoto?> pick({
    StudentAvatarSource source = StudentAvatarSource.gallery,
  }) async {
    this.source = source;
    calls++;
    if (error != null) throw error!;
    return selected;
  }
}

class Avatars implements StudentAvatarGateway {
  final uploads = <String>[];
  final removals = <String>[];
  bool fail = false;
  String url = photoUrl;
  Completer<ProfileModel>? pending;
  @override
  Future<ProfileModel> upload(String id, StudentAvatarPhoto image) async {
    uploads.add(id);
    if (fail) throw StateError('offline');
    return pending == null ? record(avatar: url) : await pending!.future;
  }

  @override
  Future<ProfileModel> remove(String id) async {
    removals.add(id);
    if (fail) throw StateError('offline');
    return record();
  }
}

class AvatarService extends AuthService {
  int uploads = 0, removes = 0;
  bool signedIn = true;
  String returnedId = 'account-a';
  String? mime;
  @override
  get currentUser => signedIn ? FakeUser() : null;
  @override
  Future<ProfileModel> uploadProfileAvatar({
    required Uint8List bytes,
    required String fileName,
    String contentType = 'image/jpeg',
  }) async {
    uploads++;
    mime = contentType;
    return record(avatar: photoUrl, id: returnedId);
  }

  @override
  Future<ProfileModel> removeProfileAvatar() async {
    removes++;
    return record(id: returnedId);
  }
}

Future<void> openProfile(WidgetTester tester) async {
  await tapKey(tester, 'student-settings');
  await tapKey(tester, 'edit-profile');
}

Future<void> choosePhoto(WidgetTester tester) async {
  await tapKey(tester, 'change-profile-photo');
  await tapKey(tester, 'choose-profile-photo');
}

String? avatarAt(WidgetTester tester, String key) => tester
    .widget<StudentProfileAvatar>(
      find.byKey(ValueKey(key), skipOffstage: false),
    )
    .url;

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
  test('avatar rejects oversized or unsupported bytes and decoder rejects forged images', () async {
    expect(
      () => StudentAvatarPhoto(
        name: 'bad.txt',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
      throwsA(isA<StudentAvatarProblem>()),
    );
    expect(
      () => StudentAvatarPhoto(
        name: 'huge.png',
        bytes: Uint8List(StudentAvatarPhoto.maxBytes + 1),
      ),
      throwsA(isA<StudentAvatarProblem>()),
    );
    final forged = StudentAvatarPhoto(
      name: 'fake.png',
      bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
    );
    await expectLater(
      validateAvatarPhoto(forged),
      throwsA(isA<StudentAvatarProblem>()),
    );
    await validateAvatarPhoto(photo());
  });
  test('gallery picker uses bounded images, supports cancel and maps denied permission', () async {
    final native = RecordingImagePicker()
      ..image = XFile.fromData(png(), name: 'avatar.png');
    final picker = DeviceStudentAvatarPicker(picker: native);
    expect((await picker.pick())!.contentType, 'image/png');
    expect(native.source, ImageSource.gallery);
    expect(native.width, 1024);
    expect(native.metadata, isFalse);
    native.image = null;
    expect(await picker.pick(), isNull);
    native.error = PlatformException(code: 'photo_access_denied');
    await expectLater(
      picker.pick(),
      throwsA(
        isA<StudentAvatarProblem>().having(
          (e) => e.messageKey,
          'key',
          'avatarPermission',
        ),
      ),
    );
  });
  test('camera picker delegates to system camera and maps unavailable/denied states', () async {
    final native = RecordingImagePicker()
      ..image = XFile.fromData(png(), name: 'camera.png');
    final picker = DeviceStudentAvatarPicker(picker: native);
    expect(
      (await picker.pick(source: StudentAvatarSource.camera))!.contentType,
      'image/png',
    );
    expect(native.source, ImageSource.camera);
    expect(native.width, 1024);
    native.error = PlatformException(code: 'camera_access_denied');
    await expectLater(
      picker.pick(source: StudentAvatarSource.camera),
      throwsA(
        isA<StudentAvatarProblem>().having(
          (e) => e.messageKey,
          'key',
          'avatarCameraPermission',
        ),
      ),
    );
    native.error = null;
    native.cameraAvailable = false;
    await expectLater(
      picker.pick(source: StudentAvatarSource.camera),
      throwsA(
        isA<StudentAvatarProblem>().having(
          (e) => e.messageKey,
          'key',
          'avatarCameraUnavailable',
        ),
      ),
    );
  });
  test(
    'adapter checks identity, validates upload bytes, and delegates removal',
    () async {
      final service = AvatarService();
      final gateway = SupabaseStudentAvatarGateway(service: service);
      expect((await gateway.upload('account-a', photo())).avatarUrl, photoUrl);
      expect(service.mime, 'image/png');
      expect((await gateway.remove('account-a')).avatarUrl, isNull);
      expect(service.removes, 1);
      await expectLater(
        gateway.upload('other-account', photo()),
        throwsStateError,
      );
      expect(service.uploads, 1);
      service.returnedId = 'other-account';
      await expectLater(gateway.remove('account-a'), throwsStateError);
      service.signedIn = false;
      await expectLater(gateway.remove('account-a'), throwsStateError);
    },
  );

  late FakeAuth auth;
  late AvatarPicker picker;
  late Avatars gateway;
  late Map<String, String> preferences;
  StudentPreferences store(String id) => StudentPreferences(
    studentId: id,
    readString: (key) async => preferences[key],
    writeString: (key, value) async {
      preferences[key] = value;
    },
  );
  setUp(() {
    auth = FakeAuth()..restored = record();
    picker = AvatarPicker();
    gateway = Avatars();
    preferences = {};
  });
  tearDown(() async {
    await auth.events.close();
  });
  MyApp app({String language = 'en', bool dark = false}) => MyApp(
    auth: auth,
    avatarGateway: gateway,
    avatarPicker: picker,
    profileGateway: FakeProfileGateway(),
    accountPreferences: store,
    initialPreferences: StudentPreferenceSnapshot(
      locale: Locale(language),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    ),
  );

  testWidgets(
    'camera photo is previewed and inspected before Save changes uploads it',
    (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await tapKey(tester, 'change-profile-photo');
      await tapKey(tester, 'take-profile-photo');
      expect(picker.source, StudentAvatarSource.camera);
      expect(gateway.uploads, isEmpty);
      final preview = tester.widget<StudentProfileAvatar>(
        find.byKey(const ValueKey('edit-profile-avatar'), skipOffstage: false),
      );
      expect(preview.previewBytes, isNotNull);
      expect(avatarAt(tester, 'home-avatar'), isNull);
      final review = find.byKey(
        const ValueKey('review-profile-photo'),
        skipOffstage: false,
      );
      await tester.ensureVisible(review);
      await tester.pumpAndSettle();
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Close'));
      await tester.pumpAndSettle();
      await tapKey(tester, 'save-profile');
      expect(gateway.uploads, ['account-a']);
      expect(avatarAt(tester, 'settings-avatar'), photoUrl);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(avatarAt(tester, 'home-avatar'), photoUrl);
      expect(preferences.values.any((v) => v.contains('avatar_')), isFalse);
    },
  );
  testWidgets('gallery replacement stays a draft until saved', (tester) async {
    auth.restored = record(avatar: photoUrl);
    gateway.url = replacementUrl;
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openProfile(tester);
    await choosePhoto(tester);
    expect(picker.source, StudentAvatarSource.gallery);
    expect(gateway.uploads, isEmpty);
    expect(avatarAt(tester, 'settings-avatar'), photoUrl);
    await tapKey(tester, 'save-profile');
    expect(gateway.uploads, ['account-a']);
    expect(avatarAt(tester, 'settings-avatar'), replacementUrl);
  });
  testWidgets(
    'discarding photo-only edits never uploads and keeps the previous avatar',
    (tester) async {
      auth.restored = record(avatar: photoUrl);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await choosePhoto(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discard-profile')), findsOneWidget);
      await tapKey(tester, 'discard-profile');
      expect(gateway.uploads, isEmpty);
      expect(avatarAt(tester, 'settings-avatar'), photoUrl);
    },
  );
  testWidgets(
    'failed upload retains preview and clearly explains partial details save before retry',
    (tester) async {
      auth.restored = record(avatar: photoUrl);
      gateway.fail = true;
      gateway.url = replacementUrl;
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await tester.enterText(
        find.byKey(const ValueKey('profile-name-input')),
        'Changed name',
      );
      await choosePhoto(tester);
      expect(gateway.uploads, isEmpty);
      await tapKey(tester, 'save-profile');
      expect(
        find.textContaining(
          'Your profile details were saved, but the photo update was not confirmed',
        ),
        findsOneWidget,
      );
      expect(avatarAt(tester, 'settings-avatar'), photoUrl);
      expect(
        tester
            .widget<StudentProfileAvatar>(
              find.byKey(
                const ValueKey('edit-profile-avatar'),
                skipOffstage: false,
              ),
            )
            .previewBytes,
        isNotNull,
      );
      gateway.fail = false;
      await tapKey(tester, 'save-profile');
      expect(avatarAt(tester, 'settings-avatar'), replacementUrl);
      expect(gateway.uploads.length, 2);
    },
  );
  testWidgets(
    'removal is previewed, can be undone, and deletes only when saved',
    (tester) async {
      auth.restored = record(avatar: photoUrl);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await tapKey(tester, 'change-profile-photo');
      await tapKey(tester, 'remove-profile-photo');
      expect(gateway.removals, isEmpty);
      expect(avatarAt(tester, 'edit-profile-avatar'), isNull);
      expect(avatarAt(tester, 'settings-avatar'), photoUrl);
      await tapKey(tester, 'change-profile-photo');
      await tapKey(tester, 'undo-profile-photo');
      expect(avatarAt(tester, 'edit-profile-avatar'), photoUrl);
      await tapKey(tester, 'change-profile-photo');
      await tapKey(tester, 'remove-profile-photo');
      await tapKey(tester, 'save-profile');
      expect(gateway.removals, ['account-a']);
      expect(avatarAt(tester, 'settings-avatar'), isNull);
    },
  );
  testWidgets(
    'cancelled gallery does not upload or modify the existing photo',
    (tester) async {
      auth.restored = record(avatar: photoUrl);
      picker.selected = null;
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await choosePhoto(tester);
      expect(gateway.uploads, isEmpty);
      expect(avatarAt(tester, 'edit-profile-avatar'), photoUrl);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('discard-profile')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('invalid form never uploads a pending photo', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openProfile(tester);
    await choosePhoto(tester);
    await tester.enterText(
      find.byKey(const ValueKey('profile-name-input')),
      '',
    );
    await tapKey(tester, 'save-profile');
    expect(gateway.uploads, isEmpty);
    expect(find.byKey(const ValueKey('save-profile')), findsOneWidget);
  });
  testWidgets(
    'server photo restores after restart and survives saving local details',
    (tester) async {
      auth.restored = record(avatar: photoUrl);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await tester.enterText(
        find.byKey(const ValueKey('profile-phone-input')),
        '+60123456789',
      );
      await tapKey(tester, 'save-profile');
      expect(avatarAt(tester, 'settings-avatar'), photoUrl);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(avatarAt(tester, 'home-avatar'), photoUrl);
      expect(
        preferences.values.any((v) => v.contains('profile-avatars')),
        isFalse,
      );
    },
  );
  testWidgets(
    'pending save blocks duplicate actions and ignores an upload response after logout',
    (tester) async {
      gateway.pending = Completer<ProfileModel>();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await openProfile(tester);
      await choosePhoto(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('save-profile')));
      await tester.tap(find.byKey(const ValueKey('save-profile')));
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<TextButton>(
              find.byKey(
                const ValueKey('change-profile-photo'),
                skipOffstage: false,
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('save-profile')))
            .onPressed,
        isNull,
      );
      auth.events.add(null);
      await tester.pumpAndSettle();
      gateway.pending!.complete(record(avatar: photoUrl));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final language in ['en', 'ms', 'zh']) {
    testWidgets(
      'profile photo controls fit a small phone with enlarged $language text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.8;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          app(language: language, dark: language == 'zh'),
        );
        await tester.pumpAndSettle();
        await openProfile(tester);
        await tapKey(tester, 'change-profile-photo');
        expect(
          find.byKey(const ValueKey('choose-profile-photo')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
