import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../features/profile/models/student_profile_ui_model.dart';

class StudentPreferenceSnapshot {
  const StudentPreferenceSnapshot({
    this.displayName,
    this.profile,
    this.locale = const Locale('en'),
    this.themeMode = ThemeMode.system,
  });
  final String? displayName;
  final StudentProfileUiModel? profile;
  final Locale locale;
  final ThemeMode themeMode;
}

/// Device cache only; the signed-in account name comes from the profile service.
/// Phone/programme are local details. Entries are scoped to the signed-in student;
/// locale and appearance follow this installation. Never store tokens here.
class StudentPreferences {
  StudentPreferences({
    required this.studentId,
    required this.readString,
    required this.writeString,
  });
  factory StudentPreferences.device({required String studentId}) {
    final preferences = SharedPreferencesAsync();
    return StudentPreferences(
      studentId: studentId,
      readString: preferences.getString,
      writeString: preferences.setString,
    );
  }
  final String studentId;
  final Future<String?> Function(String key) readString;
  final Future<void> Function(String key, String value) writeString;
  String get _profileKey => 'campussafe.student.$studentId.profile';
  String get _nameKey => 'campussafe.student.$studentId.displayName';
  static const _languageKey = 'campussafe.ui.language';
  static const _themeKey = 'campussafe.ui.theme';

  Future<StudentPreferenceSnapshot> load() async {
    final values = await Future.wait([
      readString(_nameKey),
      readString(_languageKey),
      readString(_themeKey),
      readString(_profileKey),
    ]);
    final name = values[0]?.trim();
    final validName =
        name != null &&
        name.isNotEmpty &&
        name.characters.length <= 60 &&
        !RegExp(r'[\x00-\x1F\x7F]').hasMatch(name);
    StudentProfileUiModel? profile;
    try {
      if (values[3] != null) {
        final data = jsonDecode(values[3]!) as Map<String, dynamic>;
        final profileName = data['displayName'] as String;
        if (profileName.trim().isNotEmpty &&
            profileName.characters.length <= 60 &&
            !RegExp(r'[\x00-\x1F\x7F]').hasMatch(profileName)) {
          profile = StudentProfileUiModel(
            displayName: profileName.trim(),
            studentId: studentId,
            phone: data['phone'] as String? ?? '',
            programme: data['programme'] as String? ?? '',
          );
        }
      }
    } catch (_) {
      /* Ignore malformed local preferences; retain legacy name. */
    }
    return StudentPreferenceSnapshot(
      displayName: profile?.displayName ?? (validName ? name : null),
      profile: profile,
      locale: Locale(
        ['en', 'ms', 'zh'].contains(values[1]) ? values[1]! : 'en',
      ),
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == values[2],
        orElse: () => ThemeMode.system,
      ),
    );
  }

  Future<void> saveName(String name) async {
    final existing = await load();
    if (existing.profile case final profile?) {
      await saveProfile(profile.copyWith(displayName: name));
    } else {
      await writeString(_nameKey, name);
    }
  }

  Future<void> saveProfile(StudentProfileUiModel profile) {
    if (profile.studentId != studentId) {
      throw ArgumentError('Profile student does not match preference scope.');
    }
    return writeString(_profileKey, jsonEncode(profile.toPreferences()));
  }

  Future<void> saveLocale(Locale locale) =>
      writeString(_languageKey, locale.languageCode);
  Future<void> saveTheme(ThemeMode mode) => writeString(_themeKey, mode.name);
}
