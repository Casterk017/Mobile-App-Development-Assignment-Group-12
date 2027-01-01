import '../../../../Database/database.dart';

/// Updates only the account's display name. Contact details remain device-local.
abstract class StudentProfileGateway {
  Future<ProfileModel> saveName(String studentId, String displayName);
}

class SupabaseStudentProfileGateway implements StudentProfileGateway {
  SupabaseStudentProfileGateway({AuthService? service, this.cache})
    : _service = service ?? AuthService();
  final AuthService _service;
  final OfflineCacheService? cache;
  @override
  Future<ProfileModel> saveName(String studentId, String displayName) async {
    final name = displayName.trim();
    if (_service.currentUser?.id != studentId ||
        name.isEmpty ||
        name.length > 60 ||
        RegExp(r'[\x00-\x1F\x7F]').hasMatch(name)) {
      throw StateError('Invalid student profile update.');
    }
    final saved = await _service.updateMyProfile(displayName: name);
    if (saved.id != studentId || saved.role != UserRole.user) {
      throw StateError('Profile did not match this student.');
    }
    if (cache != null) {
      try {
        await cache!.updateCachedStudentProfile(saved);
      } catch (_) {}
    }
    return saved;
  }
}

class StudentProfileSaveProblem implements Exception {
  const StudentProfileSaveProblem(this.messageKey);
  final String messageKey;
}
