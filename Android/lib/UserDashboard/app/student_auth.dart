import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../Database/database.dart';

/// Authentication only. Other feature services are connected in later steps.
abstract class StudentAuthGateway {
  Future<ProfileModel?> restore();
  Future<ProfileModel> signIn(String email, String password);
  Future<ProfileModel?> register({
    required String email,
    required String password,
    required String displayName,
    required String publicAlias,
  });
  Future<void> signOut();
  Stream<void> get signedOut;
}

Future<StudentAuthGateway> connectStudentAuth({
  OfflineCacheService? cache,
}) async {
  await dotenv.load(fileName: '.env');
  final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
  final key =
      (dotenv.env['SUPABASE_ANON_KEY'] ??
              dotenv.env['SUPABASE_PUBLISHABLE_KEY'])
          ?.trim() ??
      '';
  if (Uri.tryParse(url)?.scheme != 'https' || !isPublicStudentKey(key)) {
    throw const StudentAuthProblem('authSetupRequired');
  }
  await DatabaseConfig.initializeWithCredentials(url: url, anonKey: key);
  return SupabaseStudentAuthGateway(cache: cache);
}

/// Prevent accidentally shipping a server key in the mobile authentication flow.
bool isPublicStudentKey(String key) {
  if (key.startsWith('sb_publishable_')) return key.length > 20;
  try {
    final segments = key.split('.');
    if (segments.length != 3) return false;
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(segments[1]))),
    );
    return payload is Map && payload['role'] == 'anon';
  } catch (_) {
    return false;
  }
}

abstract interface class StudentProfileCacheState {
  CachedResult<CachedProfileSnapshot>? cachedProfileFor(String studentId);
}

class SupabaseStudentAuthGateway
    implements StudentAuthGateway, StudentProfileCacheState {
  SupabaseStudentAuthGateway({AuthService? service, this.cache})
    : _service = service ?? AuthService();
  final AuthService _service;
  final OfflineCacheService? cache;
  CachedResult<CachedProfileSnapshot>? _restored;
  @override
  CachedResult<CachedProfileSnapshot>? cachedProfileFor(String studentId) =>
      _restored?.data.profile.id == studentId ? _restored : null;
  @override
  Future<ProfileModel?> restore() async {
    final id = _service.currentUser?.id;
    if (id != null && cache != null) {
      final saved = await cache!.getProfileAndRanks(id);
      if (_service.currentUser?.id != id || saved.data.profile.id != id) {
        throw StateError('Restored profile account changed.');
      }
      _restored = saved;
      return saved.data.profile;
    }
    final profile = await _service.getCurrentProfile();
    if (profile == null && _service.currentUser != null) {
      throw const StudentAuthProblem('authProfileMissing');
    }
    return profile;
  }

  @override
  Future<ProfileModel> signIn(String email, String password) async {
    try {
      final profile = await _service.signIn(email: email, password: password);
      _restored = null;
      if (cache != null) {
        try {
          await cache!.updateCachedStudentProfile(profile);
        } catch (_) {}
      }
      return profile;
    } catch (_) {
      // Do not retain a session when profile loading failed after authentication.
      try {
        await _service.signOut();
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<ProfileModel?> register({
    required String email,
    required String password,
    required String displayName,
    required String publicAlias,
  }) async {
    try {
      return (await _service.registerStudent(
        email: email,
        password: password,
        displayName: displayName,
        publicAlias: publicAlias,
      )).profile;
    } catch (_) {
      try {
        await _service.signOut();
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _service.signOut();
  @override
  Stream<void> get signedOut => _service.authStateChanges
      .where((state) => state.event == AuthChangeEvent.signedOut)
      .map((_) {});
}

class StudentAuthProblem implements Exception {
  const StudentAuthProblem(this.messageKey);
  final String messageKey;
}

String authErrorKey(Object error, {bool signup = false}) {
  if (error is StudentAuthProblem) return error.messageKey;
  if (error is DatabaseException) {
    return switch (error.code) {
      'email_not_confirmed' => 'authConfirmEmail',
      'invalid_credentials' => 'authInvalidCredentials',
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => 'authRateLimited',
      'profile_missing' || 'profile_not_found' => 'authProfileMissing',
      _ => signup ? 'signupFailed' : 'signInFailed',
    };
  }
  return signup ? 'signupFailed' : 'signInFailed';
}

class StudentAuthController extends ChangeNotifier {
  StudentAuthController(this.gateway);
  final StudentAuthGateway gateway;
  ProfileModel? profile;
  bool restoring = false;
  bool restoreFailed = false;
  bool _disposed = false;
  int _generation = 0;
  StreamSubscription<void>? _subscription;

  Future<void> restore() async {
    final generation = ++_generation;
    restoring = true;
    restoreFailed = false;
    notifyListeners();
    _subscription ??= gateway.signedOut.listen((_) => _clear());
    try {
      final account = await gateway.restore().timeout(
        const Duration(seconds: 15),
      );
      if (account != null) await _accept(account, generation);
    } catch (_) {
      if (!_disposed && generation == _generation) restoreFailed = true;
    } finally {
      if (!_disposed && generation == _generation) {
        restoring = false;
        notifyListeners();
      }
    }
  }

  Future<void> signIn(String email, String password) async {
    final generation = ++_generation;
    await _accept(await gateway.signIn(email.trim(), password), generation);
  }

  /// true means the UI should ask the student to confirm their email.
  Future<bool> register({
    required String email,
    required String password,
    required String displayName,
    required String publicAlias,
  }) async {
    final generation = ++_generation;
    final account = await gateway.register(
      email: email.trim(),
      password: password,
      displayName: displayName.trim(),
      publicAlias: publicAlias.trim(),
    );
    if (account == null) return true;
    await _accept(account, generation);
    return false;
  }

  Future<void> _accept(ProfileModel account, int generation) async {
    if (_disposed || generation != _generation) return;
    if (account.role != UserRole.user) {
      await gateway.signOut();
      throw const StudentAuthProblem('studentAccountRequired');
    }
    profile = account;
    restoring = false;
    restoreFailed = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    await gateway.signOut();
    if (!_disposed) _clear();
  }

  void _clear() {
    if (_disposed) return;
    ++_generation;
    profile = null;
    restoring = false;
    restoreFailed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_generation;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
